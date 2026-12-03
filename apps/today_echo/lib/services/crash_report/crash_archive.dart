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
  });

  final EchoPaths paths;
  final String appVersion;
  final String platform;
  final int maxLogBytes;

  @override
  Future<File> build(CrashReport report) async {
    final safe = report.sanitized();
    final outbox = Directory('${paths.crashes.path}/outbox');
    await outbox.create(recursive: true);
    final stem = safe.id.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final file = File(
      '${outbox.path}/crash-${stem.isEmpty ? DateTime.now().millisecondsSinceEpoch : stem}.zip',
    );

    final archive = Archive();
    void add(String name, String content) {
      final bytes = utf8.encode(content);
      archive.addFile(ArchiveFile(name, bytes.length, bytes));
    }

    add('report.json', const JsonEncoder.withIndent('  ').convert(safe.toJson()));
    add(
      'environment.txt',
      [
        'app: 今日回响 $appVersion',
        'platform: $platform',
        'os: ${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
        'generatedAt: ${DateTime.now().toIso8601String()}',
        'reportId: ${safe.id}',
      ].join('\n'),
    );
    add('notes.txt', _notes);

    // 原生层统一日志：Flutter 行 + Swift 生命周期 + signal 前后现场，崩溃
    // 重启后仍可从数据根读取，不依赖用户手动跑 `log show`。
    for (final name in ['native.log', 'native.log.1']) {
      final f = File('${paths.logs.path}/$name');
      if (await f.exists()) {
        add('logs/$name', await _tail(f));
      }
    }

    // 旧安装的 app.log 仍带上（兼容旧报告），新版本不再生成。
    for (final name in ['app.log', 'app.log.1']) {
      final f = File('${paths.logs.path}/$name');
      if (await f.exists()) {
        add('logs/$name', await _tail(f));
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
      }
    }

    final bytes = ZipEncoder().encode(archive);
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  Future<String> _tail(File file, [int? cap]) async {
    final limit = cap ?? maxLogBytes;
    final length = await file.length();
    if (length <= limit) return sanitizeCrashText(await file.readAsString());
    final raf = await file.open();
    try {
      await raf.setPosition(length - limit);
      final data = await raf.read(limit);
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
      return false;
    }
  }

  static const _notes = '''
这是「今日回响」自动生成的崩溃诊断包。

包含：
- report.json：错误类型、消息、堆栈、最近 200 行日志、页面/操作线索
- environment.txt：版本、平台、系统版本、生成时间
- logs/native.log：原生层统一日志（Flutter 行 + Swift 生命周期 + 崩溃现场；已脱敏，最多 2MB；重启后仍可读取）
- logs/app.log：旧版兼容日志（仅旧安装存在时附带，不再生成）
- config/report.json：只记录是否配置了 GitHub token，不含 token 本身
- config/llm.json：已脱敏的模型配置
- native/：尚未导入的原生崩溃原始 JSON（信号 / 异常与回溯）

不包含：录音、数据库、转写或总结正文。

可直接把本 zip 拖到 GitHub 工单的附件区。
''';
}

/// macOS 在 Finder 中选中文件；其他平台返回 false，由调用方只复制路径。
Future<bool> revealArchive(String path) async {
  if (!Platform.isMacOS) return false;
  try {
    final result = await Process.run('open', ['-R', path]);
    return result.exitCode == 0;
  } catch (_) {
    return false;
  }
}
