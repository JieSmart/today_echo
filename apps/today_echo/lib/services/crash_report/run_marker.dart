/// 异常退出 marker：正常启动写、正常退出删，崩溃 / 被系统终止则留下。
///
/// marker 文件是 `<dataRoot>/logs/run.json`，内容
/// `{pid, startedAt, version, build}`。下次启动时：
/// - 存在旧 marker → 上次没有正常退出，生成一条 `AbnormalExit` 报告；
/// - `crashes/native/` 里已有 `native-*.json` → 不生成 generic 报告，
///   交给 `NativeCrashScanner` 导入，避免一次崩溃两条；
/// - 报告落库成功后才删旧 marker；落库失败保留，下次启动重试。
///
/// 只在 macOS 装配（Android 行为不变），但类本身不依赖平台 API，便于测试。
library;

import 'dart:convert';
import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';

import '../native_log_bridge.dart';

/// 异常退出的错误类型（UI 与测试只认这个字符串）。
const String abnormalExitErrorType = 'AbnormalExit';

/// 异常退出报告的固定文案。
const String abnormalExitMessage = '上次没有正常退出（可能是闪退或被系统终止）';

final class RunMarker {
  RunMarker({
    required this.paths,
    required this.store,
    required this.appVersion,
    required this.appBuild,
    String? platform,
    DateTime Function()? now,
    Future<void> Function(String path)? nativeSetMarker,
    Future<void> Function()? nativeClearMarker,
  }) : platform = platform ?? _platformLabel(),
       _now = now ?? DateTime.now,
       _nativeSetMarker = nativeSetMarker ?? NativeLogBridge.setRunMarker,
       _nativeClearMarker = nativeClearMarker ?? NativeLogBridge.clearRunMarker;

  final EchoPaths paths;
  final CrashReportStore store;
  final String appVersion;
  final String appBuild;

  /// 展示用平台名（`macOS`）。
  final String platform;

  final DateTime Function() _now;
  final Future<void> Function(String path) _nativeSetMarker;
  final Future<void> Function() _nativeClearMarker;

  /// marker 文件路径。
  File get markerFile => paths.runMarkerFile;

  /// 当前进程的 marker（数据根切换重启等出口在 `exit(0)` 前主动清理）。
  static RunMarker? current;

  /// 启动时调用：处理旧 marker（如有），删掉它，再写当前进程 marker。
  ///
  /// [nativeCrashImported] 表示本轮 `NativeCrashScanner.scan()` 刚导入过
  /// 原生崩溃（原文件已被删除，仅凭目录已判断不出来）。此时同样跳过
  /// generic 报告，避免同一次崩溃生成两条。
  ///
  /// 落盘失败只记日志并保留旧 marker，绝不抛错阻断启动。
  Future<void> recoverAndMark({bool nativeCrashImported = false}) async {
    current = this;
    final watch = Stopwatch()..start();
    EchoLog.info(EchoTag.startup, '检查异常退出标记');
    final marker = paths.runMarkerFile;
    final previous = await _readPrevious(marker);

    if (previous != null) {
      EchoLog.debug(
        EchoTag.startup,
        '发现上次运行标记（开始于 ${previous.startedAt.toIso8601String()}、'
        '版本 ${previous.version.isEmpty ? '未知' : previous.version}）',
      );
      final nativePending = await _hasPendingNativeCrash();
      if (nativeCrashImported || nativePending) {
        EchoLog.info(EchoTag.startup, '检测到上次异常退出，已有原生崩溃现场，交由原生导入处理');
      } else {
        final report = await _reportFor(previous);
        try {
          await store.save(report);
          EchoLog.info(EchoTag.startup, '已生成异常退出报告（${report.id}）');
        } catch (error, stackTrace) {
          // 保留旧 marker 下次重试；不写当前 marker，避免覆盖掉待处理的现场。
          echoLogError('启动', '异常退出报告落盘失败，保留标记下次重试', error, stackTrace);
          return;
        }
      }
      try {
        if (await marker.exists()) await marker.delete();
        EchoLog.debug(EchoTag.startup, '已删除旧运行标记');
      } catch (error, stackTrace) {
        echoLogError('启动', '删除旧运行标记失败', error, stackTrace);
      }
    } else {
      EchoLog.debug(EchoTag.startup, '没有上次运行标记（上次正常退出或首次启动）');
    }

    await _writeCurrent(marker);
    EchoLog.info(EchoTag.startup, '异常退出标记检查完成（${watch.elapsedMilliseconds}ms）');
  }

  /// 正常退出清理：删除 marker 并通知原生层清掉路径。
  ///
  /// 托盘「退出」在 `exit(0)` 前显式调用；macOS 原生侧另有
  /// `applicationWillTerminate` 与 `atexit` 兜底。
  Future<void> clear() async {
    EchoLog.info(EchoTag.startup, '清理运行标记（正常退出）');
    if (identical(current, this)) current = null;
    try {
      final marker = paths.runMarkerFile;
      if (await marker.exists()) await marker.delete();
    } catch (error, stackTrace) {
      echoLogError('启动', '删除运行标记失败', error, stackTrace);
    }
    try {
      await _nativeClearMarker();
    } catch (error, stackTrace) {
      echoLogError('启动', '通知原生层清理运行标记失败', error, stackTrace);
    }
  }

  Future<_PreviousRun?> _readPrevious(File marker) async {
    bool exists;
    try {
      exists = await marker.exists();
    } catch (error) {
      EchoLog.warning(EchoTag.startup, '检查运行标记失败（${error.runtimeType}）');
      return null;
    }
    if (!exists) return null;

    Map<String, Object?>? raw;
    try {
      final decoded = jsonDecode(await marker.readAsString());
      if (decoded is Map) raw = Map<String, Object?>.from(decoded);
    } catch (error, stackTrace) {
      // 文件在但内容坏了：仍是「上次没正常退出」的证据，用文件时间兜底。
      echoLogError('启动', '运行标记内容解析失败，使用文件时间兜底', error, stackTrace);
    }

    DateTime startedAt;
    final rawStartedAt = raw?['startedAt'];
    final parsed = rawStartedAt is String ? DateTime.tryParse(rawStartedAt) : null;
    if (parsed != null) {
      startedAt = parsed.toLocal();
    } else {
      try {
        startedAt = (await marker.lastModified()).toLocal();
      } catch (_) {
        EchoLog.verbose(EchoTag.startup, '读取运行标记文件时间失败，用当前时间兜底');
        startedAt = _now();
      }
    }

    return _PreviousRun(
      startedAt: startedAt,
      version: _text(raw?['version']),
      build: _text(raw?['build']),
    );
  }

  Future<CrashReport> _reportFor(_PreviousRun previous) async {
    List<String> logs = const [];
    try {
      logs = await LogTailReader.readTail(paths.appLogFile, maxLines: 200);
    } catch (error, stackTrace) {
      echoLogError('启动', '读取异常退出现场日志失败', error, stackTrace);
    }

    return CrashReport(
      id: CrashReport.newId(previous.startedAt),
      occurredAt: previous.startedAt,
      appVersion: previous.version.isEmpty ? appVersion : previous.version,
      appBuild: previous.build.isEmpty ? appBuild : previous.build,
      platform: platform,
      osVersion: Platform.operatingSystemVersion,
      errorType: abnormalExitErrorType,
      message: abnormalExitMessage,
      stack: '',
      recentLogs: logs,
    ).sanitized();
  }

  Future<void> _writeCurrent(File marker) async {
    final payload = jsonEncode({
      'pid': pid,
      'startedAt': _now().toIso8601String(),
      'version': appVersion,
      'build': appBuild,
    });
    try {
      await marker.parent.create(recursive: true);
      final tmp = File('${marker.path}.tmp');
      await tmp.writeAsString(payload, flush: true);
      await tmp.rename(marker.path);
      EchoLog.debug(EchoTag.startup, '已写入当前进程运行标记');
    } catch (error, stackTrace) {
      echoLogError('启动', '写入运行标记失败', error, stackTrace);
      return;
    }
    try {
      await _nativeSetMarker(marker.path);
    } catch (error, stackTrace) {
      echoLogError('启动', '通知原生层运行标记失败', error, stackTrace);
    }
  }

  /// 原生崩溃文件是否还在等下一轮导入；读取目录失败时按「没有」处理。
  Future<bool> _hasPendingNativeCrash() async {
    final dir = paths.nativeCrashes;
    try {
      if (!await dir.exists()) return false;
      await for (final entity in dir.list()) {
        if (entity is! File) continue;
        final name = entity.path.split(Platform.pathSeparator).last;
        if (name.startsWith('native-') && name.endsWith('.json')) return true;
      }
    } catch (error, stackTrace) {
      echoLogError('启动', '检查原生崩溃目录失败', error, stackTrace);
    }
    return false;
  }

  String _text(Object? value) => value is String ? value.trim() : '';

  static String _platformLabel() {
    if (Platform.isMacOS) return 'macOS';
    if (Platform.isAndroid) return 'Android';
    return Platform.operatingSystem;
  }
}

final class _PreviousRun {
  const _PreviousRun({required this.startedAt, required this.version, required this.build});

  final DateTime startedAt;
  final String version;
  final String build;
}
