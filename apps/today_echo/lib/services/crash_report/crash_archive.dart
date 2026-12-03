/// 崩溃数据打包：把报告、最近日志、脱敏后的配置和现场信息压成一个 zip。
///
/// 只打包诊断所需的小文件；不碰录音、数据库、转写/总结正文。
library;

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';

/// 生成崩溃压缩包；测试可注入 fake。
abstract interface class CrashArchiveBuilder {
  Future<File> build(CrashReport report);
}

/// 打开压缩包所在位置（Finder 选中 / 文件管理器）；返回是否成功。
typedef CrashArchiveOpener = Future<bool> Function(String path);

final class CrashArchive implements CrashArchiveBuilder {
  CrashArchive({
    required this.paths,
    required this.appVersion,
    required this.platform,
    this.maxLogBytes = 2 * 1024 * 1024,
    this.maxArchiveBytes = 16 * 1024 * 1024,
  });

  final EchoPaths paths;
  final String appVersion;
  final String platform;
  final int maxLogBytes;

  /// zip 内未压缩内容总上限；必需的 report/env/notes 之外，超限的日志/配置
  /// 直接跳过，避免极端情况下把几百 MB 日志读进内存。
  final int maxArchiveBytes;

  /// outbox 里最多保留的诊断包数量（按修改时间留最新）。
  static const int maxOutboxArchives = 20;

  @override
  Future<File> build(CrashReport report) async {
    final watch = Stopwatch()..start();
    final safe = report.sanitized();
    EchoLog.verbose(EchoTag.diagnostics, '生成崩溃诊断包（${safe.id}）');
    final outbox = Directory('${paths.crashes.path}/outbox');
    await outbox.create(recursive: true);
    final stem = safe.id.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final file = File(
      '${outbox.path}/crash-${stem.isEmpty ? DateTime.now().millisecondsSinceEpoch : stem}.zip',
    );

    final archive = Archive();
    var totalBytes = 0;
    bool add(String name, String content, {bool required = false}) {
      final bytes = utf8.encode(content);
      if (!required && totalBytes + bytes.length > maxArchiveBytes) {
        EchoLog.warning(EchoTag.diagnostics, '诊断包超过总上限，跳过：$name');
        return false;
      }
      archive.addFile(ArchiveFile(name, bytes.length, bytes));
      totalBytes += bytes.length;
      return true;
    }

    add('report.json', const JsonEncoder.withIndent('  ').convert(safe.toJson()), required: true);
    add(
      'environment.txt',
      [
        'app: 今日回响 $appVersion',
        'platform: $platform',
        'os: ${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
        'generatedAt: ${DateTime.now().toIso8601String()}',
        'reportId: ${safe.id}',
      ].join('\n'),
      required: true,
    );
    add('notes.txt', _notes, required: true);

    // Talker 落盘的日志：主进程 app.log + Android 服务 isolate
    // app.service.log（各自带一份 .1 轮转档）。崩溃重启后仍可从数据根读取。
    var logFiles = 0;
    for (final name in ['app.log', 'app.log.1', 'app.service.log', 'app.service.log.1']) {
      final f = File('${paths.logs.path}/$name');
      if (await f.exists()) {
        add('logs/$name', await _tail(f));
        logFiles++;
      }
    }

    // 旧安装的 native.log 只做兼容读取（系统日志退役后不再生成）。
    var legacyLogFiles = 0;
    for (final name in ['native.log', 'native.log.1']) {
      final f = File('${paths.logs.path}/$name');
      if (await f.exists()) {
        add('logs/legacy/$name', await _tail(f));
        legacyLogFiles++;
      }
    }

    final reportConfig = paths.reportConfigFile;
    if (await reportConfig.exists()) {
      add(
        'config/report.json',
        jsonEncode({'githubTokenConfigured': _hasToken(await reportConfig.readAsString())}),
      );
    }

    final llmConfig = paths.llmConfigFile;
    if (await llmConfig.exists()) {
      add('config/llm.json', sanitizeCrashText(await _tail(llmConfig, 256 * 1024)));
    }

    // 尚未导入的原生崩溃原始文件（导入成功的会在启动时删除）；放进
    // native/ 子目录，与 report.json 里的 NativeCrash 报告互为现场。
    final nativeDir = paths.nativeCrashes;
    var nativeFilesAdded = 0;
    if (await nativeDir.exists()) {
      final nativeFiles = <File>[];
      await for (final entity in nativeDir.list()) {
        if (entity is! File) continue;
        final name = entity.path.split(Platform.pathSeparator).last;
        if (name.startsWith('native-') && name.endsWith('.json')) {
          nativeFiles.add(entity);
        }
      }
      nativeFiles.sort((a, b) => a.path.compareTo(b.path));
      for (final file in nativeFiles) {
        final name = file.path.split(Platform.pathSeparator).last;
        add('native/$name', sanitizeCrashText(await _tail(file, 256 * 1024)));
        nativeFilesAdded++;
      }
    }
    EchoLog.debug(
      EchoTag.diagnostics,
      '诊断包内容：日志 $logFiles 份（旧版 $legacyLogFiles 份）、'
      '原生现场 $nativeFilesAdded 份',
    );

    try {
      final bytes = ZipEncoder().encode(archive);
      await file.writeAsBytes(bytes, flush: true);
      await _pruneOutbox(outbox);
      EchoLog.info(
        EchoTag.diagnostics,
        '崩溃诊断包已生成（${bytes.length} 字节，${watch.elapsedMilliseconds}ms）',
      );
      return file;
    } catch (error, stackTrace) {
      EchoLog.error(EchoTag.diagnostics, '写入崩溃诊断包失败', error, stackTrace);
      rethrow;
    }
  }

  /// outbox 只留最新 [maxOutboxArchives] 个 zip，避免反复上报无限占盘。
  Future<void> _pruneOutbox(Directory outbox) async {
    try {
      final files = <File>[];
      await for (final entity in outbox.list()) {
        if (entity is File && entity.path.endsWith('.zip')) files.add(entity);
      }
      if (files.length <= maxOutboxArchives) return;
      final stats = <({File file, DateTime modified})>[];
      for (final file in files) {
        stats.add((file: file, modified: (await file.stat()).modified));
      }
      stats.sort((a, b) => b.modified.compareTo(a.modified));
      var removed = 0;
      for (final item in stats.skip(maxOutboxArchives)) {
        try {
          await item.file.delete();
          removed++;
        } catch (_) {
          // 单个删不掉不影响其余。
        }
      }
      if (removed > 0) {
        EchoLog.info(EchoTag.diagnostics, '清理旧崩溃诊断包：删除 $removed 个（保留最新 $maxOutboxArchives 个）');
      }
    } catch (error) {
      EchoLog.warning(EchoTag.diagnostics, '清理崩溃诊断包失败：$error');
    }
  }

  Future<String> _tail(File file, [int? cap]) async {
    final limit = cap ?? maxLogBytes;
    final length = await file.length();
    if (length <= limit) {
      final text = sanitizeCrashText(await file.readAsString());
      EchoLog.verbose(EchoTag.diagnostics, '诊断包读取日志文件（$length 字节，全文）');
      return text;
    }
    final raf = await file.open();
    try {
      await raf.setPosition(length - limit);
      final data = await raf.read(limit);
      EchoLog.verbose(EchoTag.diagnostics, '诊断包读取日志文件（原 $length 字节，取尾部 $limit 字节）');
      return sanitizeCrashText(utf8.decode(data, allowMalformed: true));
    } finally {
      await raf.close();
    }
  }

  bool _hasToken(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map &&
          (decoded['githubToken'] is String) &&
          (decoded['githubToken'] as String).trim().isNotEmpty;
    } catch (_) {
      EchoLog.verbose(EchoTag.diagnostics, 'report.json 解析失败，按未配置 token 处理');
      return false;
    }
  }

  static const _notes = '''
这是「今日回响」自动生成的崩溃诊断包。

包含：
- report.json：错误类型、消息、堆栈、最近 200 行日志、页面/操作线索、AI 推测原因（如有）
- environment.txt：版本、平台、系统版本、生成时间
- logs/app.log：主进程 Talker 日志（Dart + 原生转发；已脱敏，最多 2MB）
- logs/app.service.log：Android 前台服务 isolate 日志（仅该端存在）
- logs/legacy/native.log：旧版原生日志（仅旧安装存在时附带，不再生成）
- config/report.json：只记录是否配置了 GitHub token，不含 token 本身
- config/llm.json：已脱敏的模型配置
- native/：尚未导入的原生崩溃原始 JSON（信号 / 异常与回溯）

不包含：录音、数据库、转写或总结正文。

可直接把本 zip 拖到 GitHub 工单的附件区。
''';
}

/// macOS 在 Finder 中选中文件；其他平台返回 false，由调用方只复制路径。
Future<bool> revealArchive(String path) async {
  if (!Platform.isMacOS) {
    EchoLog.verbose(EchoTag.diagnostics, '当前平台不支持在文件管理器中定位压缩包');
    return false;
  }
  try {
    final result = await Process.run('open', ['-R', path]);
    if (result.exitCode != 0) {
      EchoLog.warning(EchoTag.diagnostics, 'Finder 定位压缩包失败（open exit ${result.exitCode}）');
    }
    return result.exitCode == 0;
  } catch (error) {
    EchoLog.warning(EchoTag.diagnostics, '启动 open 定位压缩包失败（${error.runtimeType}）');
    return false;
  }
}
