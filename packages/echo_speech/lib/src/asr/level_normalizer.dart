/// 转写/声纹前的电平归一化。
///
/// 动机：GTCRN 降噪会把整体电平压低 8–13 dB（实测 RMS 0.0098→0.0039、
/// 0.0275→0.0063），而降噪后的文件才是送进 VAD、离线识别与说话人分离的输入。
/// Qwen3-ASR 0.6B 与 Silero VAD 对这种低电平输入明显退化：同一段录音原始电平
/// 转写正常，降噪后出现错字、漏句；先把峰值拉回工作电平即可恢复，VAD 语音覆盖率
/// 也从 60.5% 提升到 72.5%（详见提交记录中的实测对比）。
///
/// 只放大、不衰减：输入本身已高于 [normalizeLevel] 的 targetPeak 时保持原样，
/// 避免把本来正常的录音压小；只有峰值超过 1.0、存在削波风险时才往下压。
library;

import 'dart:math' as math;
import 'dart:typed_data';

/// 把 [samples] 的绝对峰值拉到 [targetPeak]（默认 0.9）。
///
/// - 增益上限 [maxGainDb]：防止近静音的底噪被放大成满幅噪声；
/// - 峰值在 `(targetPeak, 1.0]` 区间不衰减，按 1.0 增益原样返回副本；
/// - 峰值超过 1.0 时压到 [targetPeak]，防止削波；
/// - 空数组与全零输入原样返回；
/// - 始终不修改入参数组（需要放大时返回新数组）。
Float32List normalizeLevel(Float32List samples, {double targetPeak = 0.9, double maxGainDb = 30}) {
  if (samples.isEmpty) return samples;
  var peak = 0.0;
  for (final s in samples) {
    final a = s.abs();
    if (a > peak) peak = a;
  }
  if (peak == 0) return samples;

  final double gain;
  if (peak > 1.0) {
    // 已经过载：压回 targetPeak 以内防削波。
    gain = targetPeak / peak;
  } else if (peak >= targetPeak) {
    // 工作电平内的正常录音不衰减。
    gain = 1.0;
  } else {
    final maxGain = math.pow(10, maxGainDb / 20).toDouble();
    gain = math.min(targetPeak / peak, maxGain);
  }

  if (gain == 1.0) return Float32List.fromList(samples);
  final out = Float32List(samples.length);
  for (var i = 0; i < samples.length; i++) {
    out[i] = samples[i] * gain;
  }
  return out;
}
