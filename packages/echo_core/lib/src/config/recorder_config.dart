/// 自动录音的规则参数：触发防抖、预录、静音停止、分段、尾部保留与自适应增益。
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
    this.vadEnergyFallback = true,
    this.gainTargetDbfs = -22.0,
    this.maxGainDb = 24.0,
    this.noiseGateMarginDb = 6.0,
    this.noiseFloorDbfs = -70.0,
    this.minSpeechLevelDbfs = -50.0,
    this.snrThresholdDb = 8.0,
    this.stationaryStdRatio = 0.12,
    this.stationaryFrames = 60,
    this.minEnergyZcr = 0.02,
    this.maxEnergyZcr = 0.28,
    this.maxGainDuration = const Duration(seconds: 3),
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
  /// 写盘前按帧增益补齐。AutoRecorder 是唯一增益所有者，预录、WAV、离线转写
  /// 与实时字幕共用同一份 conditioned 帧；电平显示仍用 raw 峰值。
  final bool autoGain;

  /// 能量回退：Silero 未判人声时，若 raw SNR ≥ [snrThresholdDb]、非稳态、
  /// 高于 [minSpeechLevelDbfs]，且零交叉率落在 [minEnergyZcr]..[maxEnergyZcr]
  /// （像语音而非宽带噪声），也判为语音（远场小音量语音靠它触发）。
  ///
  /// 关闭后回到「只信 Silero」的旧行为，便于对照排查。
  final bool vadEnergyFallback;

  /// 写盘增益的目标 RMS 电平（dBFS，负数）。默认 -22 dBFS 是语音回放
  /// 清晰、又给突发峰值留余量的常见目标。
  final double gainTargetDbfs;

  /// 单帧最大增益（dB），防止把极轻的残余噪声推到满幅。默认 +24 dB。
  final double maxGainDb;

  /// 噪声门限高出估计底噪的裕量（dB）：人声帧需比底噪高这么多才放大。
  final double noiseGateMarginDb;

  /// 尚未观测到底噪时的保守底噪假设（dBFS）。只用于启动初期，
  /// 一旦出现非人声帧就用实测底噪替换。
  final double noiseFloorDbfs;

  /// 最低有效语音电平（dBFS）：低于该 RMS 的能量帧不参与人声回退。
  final double minSpeechLevelDbfs;

  /// 能量回退所需的最低信噪比（dB）。
  final double snrThresholdDb;

  /// 稳态判定阈值：约 1 秒能量历史的 std(rms)/mean(rms) 低于该值即候选。
  final double stationaryStdRatio;

  /// 连续多少帧满足稳态条件才确认稳态噪声（512 采样约 60 帧 ≈ 1.9 秒）。
  final int stationaryFrames;

  /// 能量回退的零交叉率下限：低于它更像低频嗡声 / 空调风扇（默认 0.02，
  /// 约 160 Hz 基频）。Silero 判人声不受此限。
  final double minEnergyZcr;

  /// 能量回退的零交叉率上限：高于它更像宽带噪声 / 白噪声（默认 0.28；
  /// 白噪声 ZCR≈0.5）。Silero 判人声不受此限。
  final double maxEnergyZcr;

  /// 单次连续放大时长上限；到点后增益快速回 1，直到出现非语音帧。
  final Duration maxGainDuration;

  /// 把时长换算成采样点数。
  int samplesOf(Duration d) => d.inMicroseconds * sampleRate ~/ Duration.microsecondsPerSecond;

  RecorderConfig copyWith({
    Duration? silenceTimeout,
    bool? autoGain,
    bool? vadEnergyFallback,
    double? gainTargetDbfs,
    double? maxGainDb,
    double? noiseGateMarginDb,
    double? noiseFloorDbfs,
    double? minSpeechLevelDbfs,
    double? snrThresholdDb,
    double? stationaryStdRatio,
    int? stationaryFrames,
    double? minEnergyZcr,
    double? maxEnergyZcr,
    Duration? maxGainDuration,
  }) => RecorderConfig(
    sampleRate: sampleRate,
    triggerDebounce: triggerDebounce,
    preRoll: preRoll,
    silenceTimeout: silenceTimeout ?? this.silenceTimeout,
    maxSegment: maxSegment,
    tailKeep: tailKeep,
    autoGain: autoGain ?? this.autoGain,
    vadEnergyFallback: vadEnergyFallback ?? this.vadEnergyFallback,
    gainTargetDbfs: gainTargetDbfs ?? this.gainTargetDbfs,
    maxGainDb: maxGainDb ?? this.maxGainDb,
    noiseGateMarginDb: noiseGateMarginDb ?? this.noiseGateMarginDb,
    noiseFloorDbfs: noiseFloorDbfs ?? this.noiseFloorDbfs,
    minSpeechLevelDbfs: minSpeechLevelDbfs ?? this.minSpeechLevelDbfs,
    snrThresholdDb: snrThresholdDb ?? this.snrThresholdDb,
    stationaryStdRatio: stationaryStdRatio ?? this.stationaryStdRatio,
    stationaryFrames: stationaryFrames ?? this.stationaryFrames,
    minEnergyZcr: minEnergyZcr ?? this.minEnergyZcr,
    maxEnergyZcr: maxEnergyZcr ?? this.maxEnergyZcr,
    maxGainDuration: maxGainDuration ?? this.maxGainDuration,
  );
}
