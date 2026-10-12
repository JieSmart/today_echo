/// 把「音频时间轴」映射为墙钟时间的 Clock，用于验证录音状态机的 startedAt。
///
/// AutoRecorder 通过 `package:clock` 取墙钟时间（片段 startedAt）；用 WAV 文件
/// 非实时喂入时，真实墙钟与音频进度脱节。直接「推送一块就推进一块」也不行：
/// WAV 源的流泵会跑到处理进度之前（AutoRecorder 的链式处理对事件无背压），
/// 触发时刻取到的 now() 会超前。[ClockAdvancingVad] 解决该问题：包住真实 VAD，
/// 在录音状态机**逐帧处理**调用 `isSpeech` 时按帧长推进虚拟时钟——这样触发
/// 时刻的 `clock.now()` 恰好等于当前帧结束的音频时间（帧粒度 32 ms）。
///
/// 测试用 `withClock` 把 [AudioTimelineClock] 注入 zone。
library;

import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:echo_core/echo_core.dart';

/// 随采样推送前进的虚拟时钟。
final class AudioTimelineClock extends Clock {
  AudioTimelineClock(DateTime t0) : _t0 = t0;

  final DateTime _t0;

  /// 已推送的音频时长。
  Duration position = Duration.zero;

  @override
  DateTime now() => _t0.add(position);

  /// 按采样数推进虚拟时间（16 kHz）。
  void advanceSamples(int samples) {
    position += Duration(microseconds: samples * Duration.microsecondsPerSecond ~/ 16000);
  }
}

/// 包装 [VoiceDetector]：每次逐帧检测前，先把虚拟时钟推进一帧。
///
/// AutoRecorder 处理到第 N 帧时才调用 `isSpeech`，因此触发/收尾时刻拿到的
/// `clock.now()` 与被处理到的音频位置严格对齐。
final class ClockAdvancingVad implements VoiceDetector {
  ClockAdvancingVad(this._inner, this._clock);

  final VoiceDetector _inner;
  final AudioTimelineClock _clock;

  @override
  int get frameSize => _inner.frameSize;

  @override
  bool isSpeech(Float32List frame) {
    _clock.advanceSamples(frame.length);
    return _inner.isSpeech(frame);
  }

  @override
  void reset() => _inner.reset();

  @override
  void dispose() => _inner.dispose();
}
