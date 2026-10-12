/// 降噪的长音频分块计算：把总采样点切成固定大小的块（纯函数，可测）。
library;

/// 一个处理块：[startSample]（含）到 [endSample]（不含）。
final class SampleChunk {
  const SampleChunk({required this.startSample, required this.endSample});

  final int startSample;
  final int endSample;

  int get length => endSample - startSample;
}

/// 把 [totalSamples] 个采样切成至多 [chunkSamples] 一块的若干连续块。
///
/// [chunkSamples] 必须 > 0；[totalSamples] 为 0 时返回空列表。
/// 尾块可短于 [chunkSamples]。
List<SampleChunk> splitChunks(int totalSamples, int chunkSamples) {
  if (chunkSamples <= 0) {
    throw RangeError.value(chunkSamples, 'chunkSamples', '必须大于 0');
  }
  if (totalSamples <= 0) {
    return const [];
  }
  final chunks = <SampleChunk>[];
  for (var start = 0; start < totalSamples; start += chunkSamples) {
    final end = (start + chunkSamples).clamp(0, totalSamples);
    chunks.add(SampleChunk(startSample: start, endSample: end));
  }
  return chunks;
}
