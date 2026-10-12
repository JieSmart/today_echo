/// 自动录音的规则参数：触发防抖、预录、静音停止、分段、尾部保留。
///
/// 所有时长在录音引擎内部按「采样点数」换算，保证用 WAV 文件喂入时结果可复现。
library;

final class RecorderConfig {
  const RecorderConfig({
    this.sampleRate = 16000,
    this.triggerDebounce = const Duration(milliseconds: 500),
    this.preRoll = const Duration(seconds: 5),
    this.silenceTimeout = const Duration(minutes: 5),
    this.maxSegment = const Duration(minutes: 60),
    this.tailKeep = const Duration(seconds: 10),
  });

  /// 采样率（单声道）。sherpa-onnx 的模型都要求 16 kHz。
  final int sampleRate;

  /// 连续检测到人声多久才算「开始说话」，过滤咳嗽、关门等短促声音。
  final Duration triggerDebounce;

  /// 触发录音时，把触发前这么长的音频一起写入，避免丢掉第一句话的开头。
  final Duration preRoll;

  /// 连续这么久没有人声就结束本段录音（用户可在设置里调整）。
  final Duration silenceTimeout;

  /// 单个文件最长时长，超过后无缝切到下一个文件。
  final Duration maxSegment;

  /// 结束录音时，最后一次人声之后保留的静音时长，其余静音丢弃。超过 [silenceTimeout] 时按后者算。
  final Duration tailKeep;

  /// 把时长换算成采样点数。
  int samplesOf(Duration d) => d.inMicroseconds * sampleRate ~/ Duration.microsecondsPerSecond;

  RecorderConfig copyWith({Duration? silenceTimeout}) => RecorderConfig(
    sampleRate: sampleRate,
    triggerDebounce: triggerDebounce,
    preRoll: preRoll,
    silenceTimeout: silenceTimeout ?? this.silenceTimeout,
    maxSegment: maxSegment,
    tailKeep: tailKeep,
  );
}
