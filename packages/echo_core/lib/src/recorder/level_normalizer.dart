/// 录音链路的自适应电平归一化：唯一增益所有者（AutoRecorder）使用。
///
/// 设计目标（B 组信号链收口）：
/// - Silero VAD 永远吃**原始帧**；这里只处理 raw 的 RMS / 底噪 / SNR，
///   输出的 conditioned 帧只在进入 recording 后用于写盘与实时字幕；监听 /
///   预录阶段只借人声回退与底噪估计参与触发，预录保存 raw；
/// - 人声判定 = Silero 判人声，或「SNR 足够 + 非稳态 + 高于最低有效电平 +
///   零交叉率像语音」；能量回退只补 VAD 漏掉的语音，不把宽带噪声当语音；
/// - 底噪只慢速跟随非语音帧，且上升限速——轻声说话不能把底噪抬高；
/// - 约 1 秒能量历史持续平稳（std/mean < 0.12）约 60 帧即判稳态噪声：
///   不累计语音、增益快速回 1；
/// - 目标 −22 dBFS，最大 +24 dB；单次连续放大不超过约 3 秒；
/// - 起音与释放都很快（约 0.5/帧），由轻到响时不会沿用旧高增益削顶。
///
/// 片段边界由 AutoRecorder 调用 [resetSegment]：复位增益与语音估计、保留
/// 底噪；会话开始调用 [reset] 全量复位。
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:echo_logging/echo_logging.dart';

/// 一帧的处理结果：条件化后的采样、最终人声判定与当前增益。
final class LevelFrame {
  const LevelFrame({required this.samples, required this.isSpeech, required this.gain});

  /// 写盘 / 预录 / 实时字幕共用的条件化采样（`clamp(raw * gain)`）。
  final Float32List samples;

  /// 最终人声判定：`silero(raw) || 能量回退`。
  final bool isSpeech;

  /// 本帧实际使用的线性增益（1 表示未放大）。
  final double gain;
}

/// 逐帧自适应归一化器：raw 进，conditioned 出。
final class AdaptiveLevelNormalizer {
  AdaptiveLevelNormalizer({
    double targetDbfs = -22.0,
    double maxGainDb = 24.0,
    double noiseGateMarginDb = 6.0,
    double noiseFloorDbfs = -70.0,
    double minSpeechLevelDbfs = -50.0,
    this.snrThresholdDb = 8.0,
    this.stationaryStdRatio = 0.12,
    this.stationaryFrames = 60,
    this.minEnergyZcr = 0.02,
    this.maxEnergyZcr = 0.28,
    this.energyFallback = true,
    this.maxBoostDuration = const Duration(seconds: 3),
    this.sampleRate = 16000,
    this.stationaryHistory = const Duration(seconds: 1),
  }) : _targetRms = _dbToRms(targetDbfs),
       _maxGain = _dbToRms(maxGainDb),
       _gateFactor = _dbToRms(noiseGateMarginDb),
       _defaultNoiseFloorRms = _dbToRms(noiseFloorDbfs),
       _minSpeechRms = _dbToRms(minSpeechLevelDbfs),
       _snrFactor = _dbToRms(snrThresholdDb) {
    _noiseFloorRms = _defaultNoiseFloorRms;
    _historyFrames = math.max(
      1,
      sampleRate * stationaryHistory.inMicroseconds ~/ (Duration.microsecondsPerSecond * 512),
    );
  }

  /// 目标语音 RMS（默认 −22 dBFS ≈ 0.0794）。
  final double _targetRms;

  /// 最大线性增益（默认 +24 dB ≈ 15.85 倍）。
  final double _maxGain;

  /// 噪声门限相对底噪的倍数（默认 +6 dB ≈ 2 倍）。
  final double _gateFactor;

  /// 尚未观测到底噪时的保守假设。
  final double _defaultNoiseFloorRms;

  /// 低于该 RMS 的能量帧不当作人声（约 −50 dBFS ≈ 0.00316）。
  final double _minSpeechRms;

  /// 能量回退所需的最低 SNR 倍数（默认 8 dB ≈ 2.51 倍）。
  final double _snrFactor;

  /// 能量回退的最低 SNR（dB），仅用于文档化诊断。
  final double snrThresholdDb;

  /// 稳态判定的 std(rms)/mean(rms) 上限。
  final double stationaryStdRatio;

  /// 连续多少帧满足稳态条件才确认稳态噪声。
  final int stationaryFrames;

  /// 能量回退的零交叉率下限（默认 0.02≈160 Hz 基频）：低于它更像低频嗡声 /
  /// 空调风扇，不算语音。Silero 判人声不受此限。
  final double minEnergyZcr;

  /// 能量回退的零交叉率上限（默认 0.28）：高于它更像宽带噪声 / 白噪声
  /// （白噪声 ZCR≈0.5），不算语音。Silero 判人声不受此限。
  final double maxEnergyZcr;

  /// 是否启用能量回退；关闭时只信 Silero（旧行为）。
  final bool energyFallback;

  /// 单次连续放大时长上限。
  final Duration maxBoostDuration;

  final int sampleRate;

  /// 稳态判定的能量历史时长（约 1 秒）。
  final Duration stationaryHistory;

  /// 能量历史保留的帧数（按 512 采样一帧换算）。
  late final int _historyFrames;

  /// 自适应底噪（线性 RMS）。
  double _noiseFloorRms = 0.0;

  /// 典型语音响度估计；仅用于「由轻到响」的跳变判定。
  double _speechRms = 0.0;

  /// 当前平滑增益。
  double _gain = 1.0;

  final _history = <double>[];
  var _historyPos = 0;
  var _stationaryRun = 0;
  var _stationary = false;

  /// 本轮连续放大的采样数。
  var _boostSamples = 0;

  /// 本轮连续放大已达上限：等一次非语音帧 / 片段复位才允许再次放大。
  var _boostExhausted = false;

  /// 当前线性增益（测试与诊断用）。
  double get currentGain => _gain;

  /// 当前底噪估计（线性 RMS）。
  double get noiseFloorRms => _noiseFloorRms;

  /// 当前帧是否已被判定为稳态噪声。
  bool get isStationary => _stationary;

  /// 当前帧是否被能量回退判为人声（不含 Silero 判定）。
  bool get energySpeech => _lastEnergySpeech;
  var _lastEnergySpeech = false;

  /// 片段级聚合（只在 resetSegment 收尾时打一条，不逐帧）：
  /// 本段处理帧数、最大线性增益、能量回退命中帧数。
  var _segmentFrames = 0;
  var _segmentMaxGain = 1.0;
  var _segmentEnergySpeechFrames = 0;

  static double _dbToRms(double db) => math.pow(10.0, db / 20.0).toDouble();

  /// 线性 RMS 转 dBFS（底噪为 0 时返回 -999）。
  static double _rmsToDb(double rms) => rms <= 0 ? -999 : 20 * (math.log(rms) / math.ln10);

  /// 新会话：底噪、增益、语音估计、稳态历史全部复位。
  void reset() {
    EchoLog.info(
      EchoTag.recorder,
      '电平归一化器全量复位（底噪回到默认 ${_rmsToDb(_defaultNoiseFloorRms).toStringAsFixed(0)} dBFS）',
    );
    _noiseFloorRms = _defaultNoiseFloorRms;
    resetSegment();
  }

  /// 片段关闭：复位增益与语音估计（下一段预录从 1 倍开始），保留底噪。
  void resetSegment() {
    if (_segmentFrames > 0) {
      EchoLog.debug(
        EchoTag.recorder,
        '增益片段统计：$_segmentFrames 帧，最大增益 ${_segmentMaxGain.toStringAsFixed(2)}x，'
        '能量回退 $_segmentEnergySpeechFrames 帧，'
        '底噪 ${_rmsToDb(_noiseFloorRms).toStringAsFixed(0)} dBFS，'
        '稳态噪声=${_stationary ? '是' : '否'}',
      );
    }
    _segmentFrames = 0;
    _segmentMaxGain = 1.0;
    _segmentEnergySpeechFrames = 0;
    _gain = 1.0;
    _speechRms = 0.0;
    _boostSamples = 0;
    _boostExhausted = false;
    _stationary = false;
    _stationaryRun = 0;
    _lastEnergySpeech = false;
    _history.clear();
    _historyPos = 0;
  }

  /// 处理一帧 raw 采样；[vadSpeech] 为 Silero VAD 对同一帧 raw 的判定。
  LevelFrame process(Float32List frame, {required bool vadSpeech}) {
    if (frame.isEmpty) {
      return LevelFrame(samples: frame, isSpeech: vadSpeech, gain: _gain);
    }
    var sumSquares = 0.0;
    var crossings = 0;
    var previous = frame.first;
    for (var i = 0; i < frame.length; i++) {
      final sample = frame[i];
      if (!sample.isFinite) {
        return LevelFrame(samples: frame, isSpeech: vadSpeech, gain: _gain);
      }
      if (i > 0 && (sample >= 0) != (previous >= 0)) {
        crossings++;
      }
      previous = sample;
      sumSquares += sample * sample;
    }
    final rms = math.sqrt(sumSquares / frame.length);
    // 零交叉率（每采样过零次数）：语音基频 180–220 Hz 约 0.023–0.028，
    // 白噪声约 0.5，空调 / 风扇低频嗡声 < 0.02。只用于能量回退，Silero
    // 判人声不受此限。
    final zcr = frame.length > 1 ? crossings / (frame.length - 1) : 0.0;

    // 1) 稳态判定（只看 raw 能量历史）。确认稳态后不累计语音、增益回 1；
    //    由轻到响的能量跳变立即解除稳态，避免噪声段之后 1 秒都不出增益。
    final wasStationary = _stationary;
    final previousMean = _historyMean();
    if (_stationary && previousMean > 0 && rms > previousMean * 1.8) {
      // 相对最近约 1 秒的均值明显跳升：人声开始，立即解除稳态。
      _stationary = false;
      _stationaryRun = 0;
    }
    _pushHistory(rms);
    final candidate = _isStationaryCandidate();
    if (candidate && _stationaryRun < stationaryFrames) {
      _stationaryRun++;
      if (_stationaryRun >= stationaryFrames) {
        _stationary = true;
      }
    } else if (!candidate) {
      _stationaryRun = 0;
      if (!_stationary) {
        // 保持已确认的稳态，直到能量跳变或持续非稳态足够久；这里若持续
        // 非稳态超过一整个历史窗口，说明环境变了，解除稳态。
        if (_history.length >= _historyFrames) {
          _stationary = false;
        }
      }
    }
    if (!wasStationary && _stationary) {
      // 确认稳态的那一刻，历史里已有的「语音证据」作废。
      _speechRms = 0.0;
    }

    // 2) 人声判定：Silero 原始判定优先，其次能量回退。能量回退只补 VAD 漏掉
    //    的语音：SNR / 非稳态 / 最低电平之外还要 ZCR 落在语音范围，避免把
    //    宽带随机底噪（ZCR≈0.5）或低频空调声（ZCR<0.02）当人声。
    final floor = _noiseFloorRms;
    final snr = floor <= 0 ? double.infinity : rms / floor;
    final energySpeech =
        energyFallback &&
        !_stationary &&
        !candidate &&
        snr >= _snrFactor &&
        rms >= _minSpeechRms &&
        zcr >= minEnergyZcr &&
        zcr <= maxEnergyZcr;
    _lastEnergySpeech = energySpeech;
    final speech = vadSpeech || energySpeech;

    // 3) 底噪只慢速跟随非语音帧；上升限速，轻声（已判人声）不抬高底噪。
    if (!speech) {
      _updateNoiseFloor(rms);
    }

    // 4) 增益目标：人声且高于门限、低于目标时才放大；稳态噪声一律回 1。
    var desired = 1.0;
    if (speech && !_stationary && !_boostExhausted) {
      final gate = floor * _gateFactor;
      if (rms > gate && rms >= _minSpeechRms && rms < _targetRms) {
        desired = (_targetRms / rms).clamp(1.0, _maxGain);
      }
    }
    if (desired > 1.0) {
      _speechRms = _speechRms <= 0 ? rms : math.max(rms, _speechRms * 0.98);
    }

    // 起音快、释放也快：由轻到响时一帧内就能把旧高增益放掉，避免削顶。
    const alpha = 0.5;
    _gain += (desired - _gain) * alpha;
    if ((_gain - 1.0).abs() < 1e-3) {
      _gain = 1.0;
    }

    // 5) 单次连续放大限时（默认约 3 秒）；到点后快速释放，直到一次非语音帧
    //    或片段复位才重新允许放大。
    if (_gain > 1.01 && speech) {
      _boostSamples += frame.length;
      if (_boostSamples >=
          sampleRate * maxBoostDuration.inMicroseconds ~/ Duration.microsecondsPerSecond) {
        _boostExhausted = true;
        desired = 1.0;
      }
    } else {
      _boostSamples = 0;
      if (!speech) {
        _boostExhausted = false;
      }
    }

    // 片段级聚合计数（不逐帧打日志，只在 resetSegment 收尾输出一条）。
    _segmentFrames++;
    if (_gain > _segmentMaxGain) {
      _segmentMaxGain = _gain;
    }
    if (energySpeech) {
      _segmentEnergySpeechFrames++;
    }
    return LevelFrame(samples: _apply(frame), isSpeech: speech, gain: _gain);
  }

  double _historyMean() {
    if (_history.isEmpty) {
      return 0;
    }
    var sum = 0.0;
    for (final value in _history) {
      sum += value;
    }
    return sum / _history.length;
  }

  void _pushHistory(double rms) {
    if (_history.length < _historyFrames) {
      _history.add(rms);
    } else {
      _history[_historyPos] = rms;
    }
    _historyPos = (_historyPos + 1) % _historyFrames;
  }

  /// 稳态候选：约 1 秒能量历史足够且 std(rms)/mean(rms) < 阈值。
  bool _isStationaryCandidate() {
    // 历史太短时 std 天然为 0，既不能据此确认稳态，也不能让能量回退在
    // 开录瞬间把一段稳定声直接判成人声（空调/风扇启动常见）。攒够约
    // 0.25 秒（8 帧）再放开能量回退；Silero 判定不受此限。
    const minFrames = 8;
    if (_history.length < minFrames) {
      return true;
    }
    var sum = 0.0;
    for (final value in _history) {
      sum += value;
    }
    final mean = sum / _history.length;
    if (mean <= 0) {
      return true;
    }
    var variance = 0.0;
    for (final value in _history) {
      final d = value - mean;
      variance += d * d;
    }
    final ratio = math.sqrt(variance / _history.length) / mean;
    return ratio < stationaryStdRatio;
  }

  void _updateNoiseFloor(double rms) {
    final floor = _noiseFloorRms;
    if (rms <= 0) {
      _noiseFloorRms = floor * 0.95;
      return;
    }
    if (rms < floor) {
      // 变安静：较快跟随，避免底噪长期偏高把轻声挡在门外。
      const downAlpha = 0.05;
      _noiseFloorRms = floor + (rms - floor) * downAlpha;
    } else {
      // 变吵：慢速跟随，且单帧上升限速（最多 1.02 倍）——空调启动不会
      // 一夜之间把底噪抬到人声电平。
      const upAlpha = 0.01;
      final capped = math.min(rms, floor * 1.02);
      _noiseFloorRms = floor + (capped - floor) * upAlpha;
    }
    if (_noiseFloorRms < _minSpeechRms / 100) {
      _noiseFloorRms = _minSpeechRms / 100;
    }
  }

  Float32List _apply(Float32List frame) {
    if (_gain <= 1.0 + 1e-6) {
      return frame;
    }
    final out = Float32List(frame.length);
    for (var i = 0; i < frame.length; i++) {
      final v = frame[i] * _gain;
      out[i] = v > _ceiling ? _ceiling : (v < -_ceiling ? -_ceiling : v);
    }
    return out;
  }

  /// 削顶阈值：留 1% 余量，避免 WAV 整数化溢出。
  static const double _ceiling = 0.99;
}

/// 旧名兼容：语音增益归一化器已演进为 [AdaptiveLevelNormalizer]。
typedef SpeechGainNormalizer = AdaptiveLevelNormalizer;
