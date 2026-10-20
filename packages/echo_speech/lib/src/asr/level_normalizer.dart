/// 转写/声纹前的电平归一化：按「典型语音响度」而不是绝对峰值定增益。
///
/// 动机：GTCRN 降噪会把整体电平压低（实测同一段录音 RMS 0.0098→0.0039、
/// 0.0275→0.0063，约 −8 ~ −13 dB），而降噪后的文件才是送进 VAD、离线识别与
/// 说话人分离的输入。电平过低时 Qwen3-ASR 与 Silero VAD 都会明显退化：同一段
/// 录音先拉回工作电平即可恢复（VAD 语音覆盖率 60.5% → 72.5%，错字与漏句减少）。
///
/// 为什么不用绝对峰值：真实录音里常有孤立爆音、拍桌、椅脚声，一个尖峰就把增益
/// 锁死——实测降噪后文件「峰值 vs 典型语音」差 12–23 dB，按峰值归一等于整段仍
/// 轻十几 dB。这里按帧能量估典型语音响度（估底噪 → 只取明显高于底噪的帧取中位
/// 数），尖峰不再吃掉增益；随后做一次削波限幅。
///
/// 只放大、不衰减：输入本就在工作区间或更响时保持原样（仅防削波），避免把正常
/// 录音压小。
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:echo_core/echo_core.dart' show echoLog;

/// 20 ms 帧（16 kHz）的采样数：足够稳定地反映响度，又能分辨句间停顿。
const int _defaultFrameSize = 320;

/// 把 [samples] 的典型语音响度拉到 [targetRms]（默认 0.08，约 −22 dBFS）。
///
/// - 典型响度：帧能量 10 分位当底噪，只取「底噪 2 倍以上」的帧取中位数；
///   语音帧占比不足 [minSpeechFraction]（几乎全静音、只有零星人声）时回退到
///   全体帧的 95 分位——宁可能量偏保守，也不把纯底噪放大成满幅噪声；
/// - 增益上限 [maxGainDb]：近静音输入不会被无限放大；
/// - 已是工作电平或更响时不衰减；峰值超过 0.99 时整体回收防削波；
/// - 空数组、全零与含 NaN / Inf 的输入原样返回；
/// - 始终不修改入参数组。
Float32List normalizeLevel(
  Float32List samples, {
  double targetRms = 0.08,
  double maxGainDb = 30,
  int frameSize = _defaultFrameSize,
  double minSpeechFraction = 0.02,
}) {
  if (samples.isEmpty) return samples;
  final typical = _estimateTypicalRms(samples, frameSize, minSpeechFraction);
  if (typical == null) return samples;

  final maxGain = math.pow(10, maxGainDb / 20).toDouble();
  // 只放大不衰减：典型响度已达目标时按 1.0 增益。
  final gain = math.min(math.max(targetRms / typical, 1.0), maxGain);
  if (gain > 1.0) {
    // 电平修复的验证点：真机走查时看这个值是否落在合理区间（通常 1~10）。
    echoLog('语音', '电平归一化：增益 ×${gain.toStringAsFixed(1)}');
  }
  if (gain == 1.0 && _peakOf(samples) <= _ceiling) return Float32List.fromList(samples);

  // 逐样本削顶而不是整体回收：孤立爆音削掉不影响识别，整体回收会把语音
  // 一起压回原电平（实测尖峰能让增益形同虚设）。语音峰值通常远低于 0.99，
  // 只有爆音与拍桌会碰到这一层。
  final out = Float32List(samples.length);
  for (var i = 0; i < samples.length; i++) {
    final v = samples[i] * gain;
    out[i] = v > _ceiling ? _ceiling : (v < -_ceiling ? -_ceiling : v);
  }
  return out;
}

/// 削顶阈值：留 1% 余量，避免写 WAV 时整数化溢出。
const double _ceiling = 0.99;

double _peakOf(Float32List samples) {
  var peak = 0.0;
  for (final s in samples) {
    final a = s.abs();
    if (a > peak) peak = a;
  }
  return peak;
}

/// 估计典型语音响度（RMS）；全零、过静或含非法值时返回 null。
double? _estimateTypicalRms(Float32List samples, int frameSize, double minSpeechFraction) {
  final size = frameSize > 0 ? frameSize : _defaultFrameSize;
  final energies = <double>[];
  for (var start = 0; start + size <= samples.length; start += size) {
    var sum = 0.0;
    for (var i = start; i < start + size; i++) {
      final v = samples[i];
      if (v.isNaN || v.isInfinite) return null;
      sum += v * v;
    }
    energies.add(math.sqrt(sum / size));
  }
  if (energies.isEmpty) {
    // 短于一个帧：退化为整段 RMS。
    var sum = 0.0;
    for (final v in samples) {
      if (v.isNaN || v.isInfinite) return null;
      sum += v * v;
    }
    final rms = math.sqrt(sum / samples.length);
    return rms <= _silenceRms ? null : rms;
  }

  energies.sort();
  final floor = _quantile(energies, 0.1);
  final speechThreshold = math.max(floor * 2, _silenceRms);
  final speech = <double>[
    for (final e in energies)
      if (e > speechThreshold) e,
  ];
  final needed = math.max(1, (energies.length * minSpeechFraction).ceil());
  final typical = speech.length >= needed ? _quantile(speech, 0.5) : _quantile(energies, 0.95);
  return typical <= _silenceRms ? null : typical;
}

/// 低于这个 RMS 视为静音（约 −140 dBFS，量化噪声量级）。
const double _silenceRms = 1e-7;

/// 已排序列表的线性插值分位。
double _quantile(List<double> sorted, double q) {
  if (sorted.isEmpty) return 0;
  if (sorted.length == 1) return sorted.first;
  final pos = (sorted.length - 1) * q.clamp(0.0, 1.0);
  final lower = pos.floor();
  final upper = pos.ceil();
  if (lower == upper) return sorted[lower];
  final weight = pos - lower;
  return sorted[lower] * (1 - weight) + sorted[upper] * weight;
}
