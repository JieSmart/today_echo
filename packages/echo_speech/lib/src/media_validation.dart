/// 转写/分离前的输入预检：把「文件不存在 / WAV 损坏 / 模型缺失或截断」变成
/// 用户能看懂、能行动的错误，避免把 sherpa 的静默失败（采样率 0 Hz、原生
/// 崩溃或空结果）当成「没识别到内容」写进文字稿。
library;

import 'dart:io';

/// 预检 WAV：[wavPath] 必须存在、至少有完整 RIFF 头且是 WAVE。
///
/// 通过后仍不能保证音频数据完整（预检只读 12 字节头），但能挡住已被清理的
/// 路径、零字节文件和把其它格式误当 WAV 的常见损坏。
void ensureReadableWav(String wavPath) {
  if (wavPath.isEmpty) {
    throw StateError('音频路径为空，无法转写（可能已被清理或数据目录已变更）');
  }
  final file = File(wavPath);
  if (!file.existsSync()) {
    throw StateError('音频文件不存在，无法转写：$wavPath（可能已被清理或数据目录已变更）');
  }
  if (file.lengthSync() < 44) {
    throw StateError('音频文件损坏（WAV 头不完整），无法转写：$wavPath');
  }
  RandomAccessFile? handle;
  try {
    handle = file.openSync();
    final header = handle.readSync(12);
    if (header.length < 12 ||
        String.fromCharCodes(header.sublist(0, 4)) != 'RIFF' ||
        String.fromCharCodes(header.sublist(8, 12)) != 'WAVE') {
      throw StateError('音频文件损坏（不是有效的 RIFF/WAVE），无法转写：$wavPath');
    }
  } on FileSystemException catch (error) {
    throw StateError('音频文件无法读取，无法转写：$wavPath（$error）');
  } finally {
    handle?.closeSync();
  }
}

/// 预检模型文件：路径必须存在且非空；`.onnx` 文件还必须大于 [minOnnxBytes]。
///
/// 体积下限不是格式校验，只用于挡住下载中断留下的空文件/截断文件；完整
/// ONNX 由原生库加载时再校验。缺失清单会一次性列出，方便用户判断是没下载
/// 还是文件被清理。
void ensureModelArtifacts(
  Iterable<String> paths, {
  required String label,
  int minOnnxBytes = 1024,
}) {
  final missing = <String>[];
  for (final path in paths) {
    final type = FileSystemEntity.typeSync(path);
    if (type == FileSystemEntityType.notFound) {
      missing.add(path);
      continue;
    }
    if (type == FileSystemEntityType.file) {
      final length = File(path).lengthSync();
      final tooSmall = length == 0 || (path.endsWith('.onnx') && length < minOnnxBytes);
      if (tooSmall) {
        missing.add(path);
      }
    } else if (type == FileSystemEntityType.directory) {
      // tokenizer 等目录只要存在即可；内部文件由原生库加载时校验。
      continue;
    } else {
      missing.add(path);
    }
  }
  if (missing.isEmpty) {
    return;
  }
  throw StateError(
    '$label缺失或损坏（${missing.length} 个文件）：${missing.join('、')}。'
    '请在设置中重新下载语音模型，或切换档位后重试。',
  );
}
