/// 模型管理实现：下载 → 校验大小 → 解压（后台 isolate）→ 原子发布。
///
/// 目录布局：`<modelsRoot>/<kind.name>/...`；下载与解压先写到
/// `<modelsRoot>/.tmp/<kind.name>/`，全部就绪后 rename 到目标目录，
/// 保证中途断电/失败不会留下半个可用目录；失败时清理临时目录。
library;

import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive.dart';
import 'package:echo_core/echo_core.dart' show ModelDownloadProgress, ModelManager, SpeechModelKind;
import 'package:path/path.dart' as p;

import 'model_downloader.dart';
import 'model_manifest.dart';

/// 模型下载/校验/解压过程中的失败。
class SpeechModelException implements Exception {
  SpeechModelException(this.message);

  final String message;

  @override
  String toString() => 'SpeechModelException: $message';
}

/// 基于 sherpa-onnx 官方 release 的 [ModelManager] 实现。
final class SherpaModelManager implements ModelManager {
  /// [specs] 默认用真实模型清单；测试可注入小体积的假清单。
  SherpaModelManager({
    required String modelsRoot,
    Map<SpeechModelKind, SpeechModelSpec>? specs,
    ModelDownloader? downloader,
  }) : paths = SpeechModelPaths(modelsRoot),
       _specs = specs ?? kSpeechModelSpecs,
       _downloader = downloader ?? DioModelDownloader();

  /// 各模型本地路径（供其他类加载模型）。
  final SpeechModelPaths paths;

  final Map<SpeechModelKind, SpeechModelSpec> _specs;

  final ModelDownloader _downloader;

  /// 某类模型所需文件是否都已就绪。
  bool isKindReady(SpeechModelKind kind) {
    final spec = _specs[kind];
    if (spec == null) {
      return false;
    }
    for (final relative in spec.requiredFiles) {
      if (!File(p.join(paths.dirOf(kind), relative)).existsSync()) {
        return false;
      }
    }
    return true;
  }

  @override
  Future<bool> isReady() async {
    for (final kind in _specs.keys) {
      if (!isKindReady(kind)) {
        return false;
      }
    }
    return true;
  }

  @override
  Stream<ModelDownloadProgress> ensureAll() async* {
    for (final kind in SpeechModelKind.values) {
      if (!_specs.containsKey(kind) || isKindReady(kind)) {
        continue;
      }
      yield* _ensureKind(kind);
    }
  }

  /// 下载、校验并原子发布单个模型；失败时清理临时目录后重新抛出。
  Stream<ModelDownloadProgress> _ensureKind(SpeechModelKind kind) async* {
    final spec = _specs[kind]!;
    final workDir = Directory(p.join(paths.root, '.tmp', kind.name));
    if (workDir.existsSync()) {
      // 清理上一次失败留下的残局。
      await workDir.delete(recursive: true);
    }
    await workDir.create(recursive: true);
    try {
      final downloadedPath = p.join(workDir.path, p.basename(spec.url));
      final received = _downloader.download(url: spec.url, savePath: downloadedPath);
      await for (final bytes in received) {
        yield ModelDownloadProgress(kind, bytes, spec.expectedBytes);
      }

      final actualBytes = await File(downloadedPath).length();
      if (actualBytes != spec.expectedBytes) {
        throw SpeechModelException(
          '模型 ${kind.name} 下载大小不符：实际 $actualBytes，'
          '期望 ${spec.expectedBytes}',
        );
      }

      if (spec.isArchive) {
        final archivePath = downloadedPath;
        final destination = workDir.path;
        final root = spec.archiveRoot!;
        await Isolate.run(
          () => extractTarBz2(
            archivePath: archivePath,
            destinationDir: destination,
            memberPrefix: root,
          ),
        );
        await File(downloadedPath).delete();
      }

      for (final relative in spec.requiredFiles) {
        if (!File(p.join(workDir.path, relative)).existsSync()) {
          throw SpeechModelException('模型 ${kind.name} 解压后缺少 $relative');
        }
      }

      // 原子发布：同卷 rename。
      final targetDir = Directory(paths.dirOf(kind));
      if (targetDir.existsSync()) {
        await targetDir.delete(recursive: true);
      }
      await workDir.rename(targetDir.path);
      yield ModelDownloadProgress(kind, spec.expectedBytes, spec.expectedBytes);
    } catch (_) {
      if (workDir.existsSync()) {
        await workDir.delete(recursive: true);
      }
      _removeTmpRootIfEmpty();
      rethrow;
    }
  }

  /// 临时根目录 `.tmp/` 空了就一并删掉，避免失败后留下空壳目录。
  void _removeTmpRootIfEmpty() {
    final tmpRoot = Directory(p.join(paths.root, '.tmp'));
    if (tmpRoot.existsSync() && tmpRoot.listSync().isEmpty) {
      tmpRoot.deleteSync();
    }
  }
}

/// 解压 tar.bz2 到 [destinationDir]，只保留文件名以 [memberPrefix] 开头的
/// 成员（防路径穿越）。在后台 isolate 中执行，避免阻塞 UI。
void extractTarBz2({
  required String archivePath,
  required String destinationDir,
  required String memberPrefix,
}) {
  final bz2Bytes = File(archivePath).readAsBytesSync();
  final tarBytes = BZip2Decoder().decodeBytes(bz2Bytes);
  final archive = TarDecoder().decodeBytes(tarBytes);
  for (final entry in archive) {
    if (!entry.isFile || !entry.name.startsWith(memberPrefix)) {
      continue;
    }
    final outPath = p.join(destinationDir, entry.name);
    if (!p.isWithin(destinationDir, p.normalize(outPath))) {
      continue;
    }
    File(outPath)
      ..createSync(recursive: true)
      ..writeAsBytesSync(entry.content);
  }
}
