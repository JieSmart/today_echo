/// 自动录音的规则参数：触发防抖、预录、静音停止、分段、尾部保留。
///
/// 所有时长在录音引擎内部按「采样点数」换算，保证用 WAV 文件喂入时结果可复现。
library;

final class RecorderConfig {
  const RecorderConfig({
    this.sampleRate = 16000,
    this.triggerDebounce = const Duration(milliseconds: 500),
    this.preRoll = const Duration(seconds: 5),
    this.silenceTimeout = const Duration(minutes: 3),
    this.maxSegment = const Duration(minutes: 60),
    this.tailKeep = const Duration(seconds: 10),
    this.autoGain = true,
    this.gainTargetDbfs = -22.0,
    this.maxGainDb = 36.0,
    this.noiseGateMarginDb = 6.0,
    this.noiseFloorDbfs = -70.0,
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

  /// 是否在写盘前把典型语音的电平归一化到 [gainTargetDbfs]。
  ///
  /// 远场 / 离麦较远时原始 WAV 往往只有 -30 dBFS 左右，回放几乎听不见；
  /// 写盘前按帧增益补齐（不放大底噪，见 [noiseGateMarginDb] /
  /// [noiseFloorDbfs]）。VAD 判为人声的帧才参与增益。
  final bool autoGain;

  /// 写盘增益的目标 RMS 电平（dBFS，负数）。默认 -22 dBFS 是语音回放
  /// 清晰、又给突发峰值留余量的常见目标。
  final double gainTargetDbfs;

  /// 单帧最大增益（dB），防止把极轻的残余噪声推到满幅。
  final double maxGainDb;

  /// 噪声门限高出估计底噪的裕量（dB）：人声帧需比底噪高这么多才放大。
  final double noiseGateMarginDb;

  /// 尚未观测到底噪时的保守底噪假设（dBFS）。只用于启动初期，
  /// 一旦出现非人声帧就用实测底噪替换。
  final double noiseFloorDbfs;

  /// 把时长换算成采样点数。
  int samplesOf(Duration d) => d.inMicroseconds * sampleRate ~/ Duration.microsecondsPerSecond;

  RecorderConfig copyWith({
    Duration? silenceTimeout,
    bool? autoGain,
    double? gainTargetDbfs,
    double? maxGainDb,
    double? noiseGateMarginDb,
    double? noiseFloorDbfs,
  }) => RecorderConfig(
    sampleRate: sampleRate,
    triggerDebounce: triggerDebounce,
    preRoll: preRoll,
    silenceTimeout: silenceTimeout ?? this.silenceTimeout,
    maxSegment: maxSegment,
    tailKeep: tailKeep,
    autoGain: autoGain ?? this.autoGain,
    gainTargetDbfs: gainTargetDbfs ?? this.gainTargetDbfs,
    maxGainDb: maxGainDb ?? this.maxGainDb,
    noiseGateMarginDb: noiseGateMarginDb ?? this.noiseGateMarginDb,
    noiseFloorDbfs: noiseFloorDbfs ?? this.noiseFloorDbfs,
  );
}
