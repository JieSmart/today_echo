/// VAD 切分质量的判据与回退决策：空段或语音覆盖率明显不足时要求回退。
///
/// 动机（工单 jiedev/today_echo#1）：VAD 切不出段时 [splitSpeechSegments]
/// 静默返回空列表，上层把「0 句」当正常结果落库；低覆盖（如 5:39 只切出
/// 一小段）同理只转出只言片语。这里把「切分结果够不够好」变成可判定的
/// 纯函数，供转写链路决定是否回退整段/分块识别并打日志。
library;

import 'dart:typed_data';

import '../vad/speech_segmenter.dart';

/// VAD 切分结果的质量评估。
final class VadSplitQuality {
  const VadSplitQuality({
    required this.spanCount,
    required this.coverage,
    required this.totalSamples,
  });

  /// 切出的语音段数。
  final int spanCount;

  /// 语音覆盖率：各段样本数之和 / 总样本数。
  final double coverage;

  /// 输入总样本数。
  final int totalSamples;

  /// 是否需要回退：切不出段，或覆盖率明显不足（正常对话录音远高于此）。
  bool get needsFallback => spanCount == 0 || coverage < minCoverage;
}

/// 覆盖率下限：低于此值认为 VAD 漏切。真人对话录音（含停顿）覆盖率通常
/// 在 50% 以上；降噪后电平退化、近静音等异常会掉到远低于此的水平。
const double minCoverage = 0.25;

/// 评估一次 VAD 切分：统计段数与覆盖率。
VadSplitQuality evaluateVadSplit(Float32List samples, List<SpeechSpan> spans) {
  var speech = 0;
  for (final span in spans) {
    speech += span.samples.length;
  }
  return VadSplitQuality(
    spanCount: spans.length,
    coverage: samples.isEmpty ? 0 : speech / samples.length,
    totalSamples: samples.length,
  );
}
