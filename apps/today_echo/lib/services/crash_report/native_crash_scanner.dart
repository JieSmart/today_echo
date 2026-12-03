/// 原生崩溃文件扫描与导入：`crashes/native/native-*.json` → [CrashReport]。
///
/// macOS 的信号处理器与 Android 的未捕获异常 / NDK 信号处理器只写原始
/// JSON（handler 内不能碰 Flutter），启动时由本扫描器统一转成现有报告模型，
/// 交给 `CrashReportStore` 落库；导入成功才删除原文件，解析/落库失败保留，
/// 下次启动重试，避免重复导入同一份崩溃。
///
/// 原生 JSON 结构（字段缺省都容错）：
/// - `source`：`macos-signal` / `android-java` / `android-native`；
/// - `timestamp`：毫秒时间戳（数字）或 ISO8601 字符串；
/// - `signal` / `signalName`：信号编号与名字（Android Java 异常没有）；
/// - `exception` / `message`：Java 未捕获异常的类名与消息；
/// - `pid` / `executable` / `thread`：进程与线程现场；
/// - `backtrace`：原生回溯文本（也接受 `stack`）。
library;

import 'dart:convert';
import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';

import 'crash_context.dart';

final class NativeCrashScanner {
  NativeCrashScanner({
    required this.paths,
    required this.store,
    required this.appVersion,
    required this.appBuild,
    String? platform,
    this.context,
    DateTime Function()? now,
    Future<List<String>> Function()? readRecentLogs,
  }) : platform = platform ?? _platformLabel(),
       _now = now ?? DateTime.now,
       _readRecentLogs =
           readRecentLogs ?? (() => LogTailReader.readTail(paths.nativeLogFile, maxLines: 200));

  final EchoPaths paths;
  final CrashReportStore store;
  final String appVersion;
  final String appBuild;

  /// 展示用平台名（`macOS` / `Android`）。
  final String platform;

  /// 页面/操作线索（启动扫描时通常为空，保留注入点便于测试）。
  final CrashContext? context;

  final DateTime Function() _now;

  /// 崩溃现场日志（默认从 `logs/native.log` 取尾部 200 行）。
  final Future<List<String>> Function() _readRecentLogs;

  /// 扫描并导入全部可解析的原生崩溃；返回成功导入的条数。
  ///
  /// 目录不存在 / 单个文件损坏 / 保存失败都只记日志，绝不打断启动。
  Future<int> scan() async {
    final watch = Stopwatch()..start();
    final dir = paths.nativeCrashes;
    if (!await dir.exists()) {
      EchoLog.verbose(EchoTag.diagnostics, '原生崩溃目录不存在，无需扫描');
      return 0;
    }
    EchoLog.info(EchoTag.diagnostics, '扫描原生崩溃目录');

    final files = <File>[];
    try {
      await for (final entity in dir.list()) {
        if (entity is! File) continue;
        final name = _baseName(entity.path);
        if (name.startsWith('native-') && name.endsWith('.json')) {
          files.add(entity);
        }
      }
    } catch (error, stackTrace) {
      echoLogError('后台错误', '扫描原生崩溃目录失败', error, stackTrace);
      return 0;
    }
    files.sort((a, b) => a.path.compareTo(b.path));
    EchoLog.debug(EchoTag.diagnostics, '发现 ${files.length} 个原生崩溃文件');

    var imported = 0;
    for (final file in files) {
      final report = await _read(file);
      if (report == null) continue;
      try {
        await store.save(report);
      } catch (error, stackTrace) {
        // 落库失败保留原文件，下次启动重试。
        echoLogError('后台错误', '原生崩溃导入失败，保留原文件：${_baseName(file.path)}', error, stackTrace);
        continue;
      }
      imported++;
      EchoLog.debug(EchoTag.diagnostics, '已导入原生崩溃 ${report.id}');
      try {
        await file.delete();
      } catch (error, stackTrace) {
        // 已导入但删不掉：保留文件只会造成下一轮覆盖同一 id，不影响本机使用。
        echoLogError('后台错误', '原生崩溃文件删除失败：${_baseName(file.path)}', error, stackTrace);
      }
    }
    if (imported > 0) {
      EchoLog.info(EchoTag.diagnostics, '已导入 $imported 条原生崩溃报告（${watch.elapsedMilliseconds}ms）');
    } else {
      EchoLog.debug(EchoTag.diagnostics, '没有可导入的原生崩溃（${watch.elapsedMilliseconds}ms）');
    }
    return imported;
  }

  Future<CrashReport?> _read(File file) async {
    final Object? decoded;
    try {
      decoded = jsonDecode(await file.readAsString());
    } catch (error, stackTrace) {
      echoLogError('后台错误', '原生崩溃文件读取/解析失败，保留原文件：${_baseName(file.path)}', error, stackTrace);
      return null;
    }
    if (decoded is! Map) {
      EchoLog.warning(EchoTag.diagnostics, '原生崩溃文件结构异常，保留原文件：${_baseName(file.path)}');
      return null;
    }
    final raw = Map<String, Object?>.from(decoded);
    EchoLog.debug(
      EchoTag.diagnostics,
      '解析原生崩溃文件 ${_baseName(file.path)}（来源 ${_text(raw['source'])}）',
    );
    final occurredAt = _timeOf(raw, file);
    final signal = _signalText(raw);
    final exception = _text(raw['exception']);
    final detail = _text(raw['message']);
    final thread = _text(raw['thread']);

    final parts = <String>[];
    if (signal != null) parts.add('信号 $signal');
    if (exception.isNotEmpty) parts.add(exception);
    if (detail.isNotEmpty) parts.add(detail);
    if (thread.isNotEmpty) parts.add('线程 $thread');
    final message = parts.isEmpty ? '原生崩溃（无更多现场）' : '原生崩溃：${parts.join('；')}';

    final stack = _stackOf(raw);
    final source = _text(raw['source']);
    final pid = raw['pid'];
    final executable = _text(raw['executable']);
    final header = [
      if (source.isNotEmpty) 'source: $source',
      if (pid != null) 'pid: $pid',
      if (executable.isNotEmpty) 'executable: $executable',
    ].join('\n');

    List<String> recentLogs = const [];
    try {
      recentLogs = await _readRecentLogs();
    } catch (error, stackTrace) {
      // 日志读取失败不能挡住崩溃导入：报告主体（信号/回溯）仍然要留下。
      echoLogError('后台错误', '读取原生崩溃现场日志失败：${_baseName(file.path)}', error, stackTrace);
    }

    return CrashReport(
      id: _idOf(file),
      occurredAt: occurredAt,
      appVersion: appVersion,
      appBuild: appBuild,
      platform: platform,
      osVersion: Platform.operatingSystemVersion,
      errorType: CrashReport.nativeCrashErrorType,
      message: message,
      stack: [if (header.isNotEmpty) header, if (stack.isNotEmpty) stack].join('\n\n'),
      recentLogs: recentLogs,
      lastAction: context?.lastAction ?? '',
      recentPage: context?.recentPage ?? '',
    ).sanitized();
  }

  /// 崩溃时间：数字按毫秒（兼容秒级旧值），字符串按 ISO8601；都失败用文件时间。
  DateTime _timeOf(Map<String, Object?> raw, File file) {
    final rawTime = raw['timestamp'];
    if (rawTime is num) {
      final value = rawTime.toInt();
      final millis = value < 100000000000 ? value * 1000 : value;
      return DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true).toLocal();
    }
    if (rawTime is String) {
      final parsed = DateTime.tryParse(rawTime);
      if (parsed != null) return parsed.toLocal();
    }
    try {
      return file.lastModifiedSync().toLocal();
    } catch (_) {
      EchoLog.verbose(EchoTag.diagnostics, '读取原生崩溃文件时间失败，用当前时间兜底');
      return _now();
    }
  }

  /// `SIGSEGV (11)` 形式的信号描述；没有信号字段返回 null。
  String? _signalText(Map<String, Object?> raw) {
    final name = _text(raw['signalName']);
    final number = raw['signal'];
    if (name.isEmpty && number == null) return null;
    final label = name.isEmpty ? 'signal' : name;
    return number == null ? label : '$label ($number)';
  }

  String _stackOf(Map<String, Object?> raw) {
    final backtrace = raw['backtrace'];
    if (backtrace is String && backtrace.trim().isNotEmpty) return backtrace;
    if (backtrace is List) {
      final lines = [for (final line in backtrace) '$line'];
      if (lines.isNotEmpty) return lines.join('\n');
    }
    return _text(raw['stack']);
  }

  /// 文件名主干作为报告 id：删除失败重试时覆盖同一条，不产生重复报告。
  String _idOf(File file) {
    final name = _baseName(file.path);
    final stem = name.endsWith('.json') ? name.substring(0, name.length - 5) : name;
    final cleaned = stem.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    return cleaned.isEmpty ? CrashReport.newId(_now()) : cleaned;
  }

  String _baseName(String path) => path.split(Platform.pathSeparator).last;

  String _text(Object? value) => value is String ? value.trim() : '';

  static String _platformLabel() {
    if (Platform.isMacOS) return 'macOS';
    if (Platform.isAndroid) return 'Android';
    return Platform.operatingSystem;
  }
}
