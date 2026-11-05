/// 流式电平归一化：逐帧跟踪典型语音响度，把过轻的输入拉到工作电平。
///
/// 动机同 level_normalizer（离线版）：MicFrameSource 为保真原始录音关闭了
/// 系统 AGC，低增益麦克风与办公室环境下输入电平可能远低于工作区间，流式
/// 识别在这种输入上错字率显著上升。离线版对整段估响度，流式不能等一段
/// 结束——这里逐帧维护两个估计：
/// - 底噪（慢跟随）：安静帧的 RMS 慢速更新，作为「语音帧」的判定基准；
/// - 语音响度（快攻慢放）：高于判定基准的帧立即拉起，之后慢速回落，
///   对应离线版的「语音帧中位数」——尖峰只影响少数帧，不抬高典型值。
///
/// 只放大、不衰减：典型响度已在工作区间或更响时增益为 1；增益上限
/// [maxGainDb] 保证近静音不会被放大成满幅噪声。增益按帧平滑移动，
/// 避免句中跳变；逐样本削顶兜底孤立爆音。
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:echo_core/echo_core.dart' show echoLog;

/// 逐帧流式电平归一化器。
final class StreamingLevelNormalizer {
  StreamingLevelNormalizer({this.targetRms = 0.08, this.maxGainDb = 30});

  /// 目标典型语音响度（与离线版 normalizeLevel 一致，约 −22 dBFS）。
  final double targetRms;

  /// 增益上限（dB）：近静音输入不会被无限放大。
  final double maxGainDb;

  /// 底噪 RMS 估计；初值取安静房间的常见量级，靠慢速更新自行收敛。
  /// 取低不取高：初值偏高会把轻声语音判成噪声、永远不抬增益（轻声恰恰是
  /// 最需要归一化的输入）。
  var _noiseRms = 0.003;

  /// 典型语音响度估计；尚无语音证据时为 0。
  var _speechRms = 0.0;

  /// 累计语音帧数：攒够 [minSpeechFrames] 帧证据才允许抬增益。
  var _speechFrames = 0;

  /// 当前生效的增益（平滑后的）。
  var _gain = 1.0;

  /// 增益日志的去抖：增益千分位变化不再记，只有 0.1 档位变化才记。
  var _lastLoggedGainStep = 0;

  /// 当前增益，测试与诊断用。
  double get gain => _gain;

  /// 处理一帧，返回放大后的采样（输入不修改）。
  Float32List process(Float32List frame) {
    if (frame.isEmpty) {
      return frame;
    }
    var sumSquares = 0.0;
    var peak = 0.0;
    for (final v in frame) {
      if (v.isNaN || v.isInfinite) {
        return frame;
      }
      sumSquares += v * v;
      final a = v.abs();
      if (a > peak) {
        peak = a;
      }
    }
    final rms = math.sqrt(sumSquares / frame.length);

    _updateEstimates(rms);
    _updateGain();
    return _apply(frame, peak);
  }

  /// 底噪慢跟随（约 0.6s 时间常数）+ 语音响度快攻慢放（回落半衰期约 20s）。
  /// 攻击限速：单帧最多把估计抬 [_attackFactor] 倍——孤立爆音（拍桌、摔门）
  /// 只把估计抬一点，持续变响约 0.25s 就跟上；否则一次爆音会把增益压死
  /// 几十秒（回落太慢），轻声段落重新变轻。
  void _updateEstimates(double rms) {
    const noiseAlpha = 0.05;
    if (rms < _noiseRms * 2 || rms < _minSpeechRms) {
      _noiseRms = _noiseRms * (1 - noiseAlpha) + rms * noiseAlpha;
    }
    const release = 0.999;
    if (rms > _speechFloor) {
      final attackCap = _speechRms <= 0 ? double.infinity : _speechRms * _attackFactor;
      _speechRms = math.max(math.min(rms, attackCap), _speechRms * release);
      _speechFrames++;
    }
  }

  /// 语音响度达标后增益向目标平滑移动：升慢（约 0.3s 收敛），降快，
  /// 只放大不衰减。
  void _updateGain() {
    final maxGain = math.pow(10, maxGainDb / 20).toDouble();
    double target = 1.0;
    if (_speechFrames >= _minSpeechFrames && _speechRms > 0) {
      target = (targetRms / _speechRms).clamp(1.0, maxGain);
    }
    const upAlpha = 0.1;
    const downAlpha = 0.5;
    final alpha = target > _gain ? upAlpha : downAlpha;
    _gain = _gain * (1 - alpha) + target * alpha;
  }

  Float32List _apply(Float32List frame, double peak) {
    if (_gain > 1.2) {
      final step = (_gain * 10).round();
      if (step != _lastLoggedGainStep) {
        _lastLoggedGainStep = step;
        echoLog('语音', '实时电平归一化：增益 ×${_gain.toStringAsFixed(1)}');
      }
    }
    if (_gain <= 1.0 + 1e-9 && peak <= _ceiling) {
      return frame;
    }
    final out = Float32List(frame.length);
    for (var i = 0; i < frame.length; i++) {
      final v = frame[i] * _gain;
      out[i] = v > _ceiling ? _ceiling : (v < -_ceiling ? -_ceiling : v);
    }
    return out;
  }

  /// 语音帧判定基准：底噪 2 倍，且不低于绝对下限（防止底噪估计塌到 0
  /// 后把量化噪声当语音）。
  double get _speechFloor => math.max(_noiseRms * 2, _minSpeechRms);

  /// 绝对最小语音电平（约 −54 dBFS）。
  static const double _minSpeechRms = 0.002;

  /// 抬增益所需的最少语音帧数（512 采样帧约 0.26s）。
  static const int _minSpeechFrames = 8;

  /// 语音响度估计的单帧攻击倍数上限（见 _updateEstimates）。
  static const double _attackFactor = 1.5;

  /// 削顶阈值：留 1% 余量，避免写盘整数化溢出。
  static const double _ceiling = 0.99;
}
