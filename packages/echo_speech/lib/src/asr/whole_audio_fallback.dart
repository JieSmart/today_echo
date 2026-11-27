/// VAD 回退的纯逻辑：把整段音频按固定时长分块，供 VAD 切分失败/低覆盖时
/// 绕过 VAD 直接识别。不依赖原生库，纯 Dart 可测。
library;

import 'dart:typed_data';

/// 一个回退分块：相对输入开头的起始采样点与样本数据。
final class FallbackChunk {
  const FallbackChunk({required this.startSample, required this.samples});

  final int startSample;
  final Float32List samples;
}

/// 把 [samples] 按约 [chunkSeconds] 秒（16 kHz）切成若干块；不足一块的尾巴
/// 也保留（末尾的话不能丢）。空输入返回空列表。
List<FallbackChunk> chunkWholeAudio(Float32List samples, {double chunkSeconds = 30.0}) {
  if (samples.isEmpty) return const [];
  final chunkSamples = (chunkSeconds * 16000).round();
  if (chunkSamples <= 0) {
    throw ArgumentError.value(chunkSeconds, 'chunkSeconds', '必须为正');
  }
  final chunks = <FallbackChunk>[];
  for (var start = 0; start < samples.length; start += chunkSamples) {
    final end = (start + chunkSamples).clamp(0, samples.length);
    chunks.add(FallbackChunk(startSample: start, samples: samples.sublist(start, end)));
  }
  return chunks;
}
