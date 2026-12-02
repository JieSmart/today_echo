/// 平台无关的自动录音状态机。
///
/// 职责：
/// - 按 VAD 的 frameSize 切帧；连续人声达到触发防抖（默认 0.5 秒）才开始录音，过滤短促声音；
/// - 触发时把此前一段预录音频（默认 5 秒）写入文件开头；
/// - 连续静音超过阈值（默认 3 分钟）结束片段，并裁掉尾部多余静音，只保留最后一次人声后
///   tailKeep（默认 10 秒，与静音超时取较小值）；
/// - 单段超过 maxSegment（默认 60 分钟）时无缝切到新文件：不再需要触发防抖，也不丢样本；
/// - finishSegment 手动结束当前片段（同静音超时的收尾口径），不打断监听；
/// - 磁盘剩余空间低于 [minFreeBytes] 时暂停监听并给出原因（开始监听时与每次开新片段前检查）；
/// - 输入流结束（如 WAV 读完）/ 出错时收尾当前片段并进入 paused
///   （[kAudioInterruptedPausePrefix]）；用户主动停止才发 stopped，供上层
///   看门狗按退避自愈重建；两者仍以 [RecorderStopReason] 区分作观测；
/// - 写盘前对 VAD 判为人声的帧做电平归一化（[SpeechGainNormalizer]），
///   远场小音量语音回放也能听见，底噪不放大；
/// - 启动代次：stop 会作废仍在进行的 start，避免延迟完成的启动把麦克风
///   重新打开；重复 start 幂等；
/// - 写盘异常时结束本段并把片段标记为 failed，不崩溃。
/// - 持有 [LiveTranscriber] 时，把每个写入盘的帧（含片段开头的预录帧）喂给它做
///   流式识别，并把它产出的行转发到 [liveTranscript]；新片段开始时复位。
///
/// 所有计时按采样点数（不按墙钟）累计，保证用 WAV 文件喂入时结果可复现；
/// 墙钟时间（片段 startedAt）通过 `package:clock` 提供，可在测试中固定。
/// 音频按帧路由：预录与写盘的粒度都是 VAD 的 frameSize，文件中的采样数是 frameSize 的整数倍。
library;

import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:clock/clock.dart';

import '../config/recorder_config.dart';
import '../contracts/audio.dart';
import '../contracts/control.dart';
import '../contracts/storage.dart';
import '../log/echo_log.dart';
import '../models/recording.dart';

/// 录音停止的原因：用于区分「用户主动停止」与「输入流异常结束」。
enum RecorderStopReason {
  /// 用户 / 上层主动调用 stopListening。
  user,

  /// 输入流自行结束（如麦克风被系统掐断、设备拔掉）。
  sourceDone,

  /// 输入流出错（读取失败、设备被占用等）。
  sourceError,
}

/// 写盘前的语音电平归一化器。
///
/// 按 VAD 的人声判定与自适应底噪门限工作：只有人声帧才可能被放大，
/// 并且帧 RMS 必须高出估计底噪 [noiseGateMarginDb]；非人声帧只用于
/// 更新底噪（取更低的实测值），增益回落到 1。增益逐帧平滑，避免逐帧
/// 跳变造成抽吸感。
final class SpeechGainNormalizer {
  SpeechGainNormalizer({
    double targetDbfs = -22.0,
    double maxGainDb = 36.0,
    double noiseGateMarginDb = 6.0,
    double noiseFloorDbfs = -70.0,
  }) : _targetRms = _dbToRms(targetDbfs),
       _maxGain = math.pow(10.0, maxGainDb / 20.0).toDouble(),
       _gateFactor = math.pow(10.0, noiseGateMarginDb / 20.0).toDouble(),
       _defaultFloorRms = _dbToRms(noiseFloorDbfs);

  final double _targetRms;
  final double _maxGain;
  final double _gateFactor;
  final double _defaultFloorRms;

  double? _observedFloorRms;
  double _gain = 1.0;

  /// 当前（平滑后的）线性增益，测试可观测。
  double get currentGain => _gain;

  static double _dbToRms(double db) => math.pow(10.0, db / 20.0).toDouble();

  /// 新会话开始时复位底噪与增益。
  void reset() {
    _observedFloorRms = null;
    _gain = 1.0;
  }

  /// 处理一帧；[isSpeech] 来自 VAD。返回写盘用的帧（无需放大时原样返回）。
  Float32List process(Float32List frame, {required bool isSpeech}) {
    if (frame.isEmpty) {
      return frame;
    }
    var sumSquares = 0.0;
    for (final sample in frame) {
      sumSquares += sample * sample;
    }
    final rms = math.sqrt(sumSquares / frame.length);
    if (rms <= 0) {
      _gain += (1.0 - _gain) * 0.2;
      return frame;
    }
    if (!isSpeech) {
      // 只信「更低」的底噪观测：人声之间的停顿通常就是底噪；
      // 不让人声帧把底噪抬高，否则远端轻声会永远过不了门限。
      final observed = _observedFloorRms;
      if (observed == null || rms < observed) {
        _observedFloorRms = rms;
      }
    }
    final floor = _observedFloorRms ?? _defaultFloorRms;
    final gate = floor * _gateFactor;
    final target = _targetRms;
    var desired = 1.0;
    if (isSpeech && rms > gate && rms < target) {
      desired = (target / rms).clamp(1.0, _maxGain);
    }
    // 起音快、释放慢：说话一开口就补上，句间停顿缓慢回落，避免抽吸。
    final smoothing = desired > _gain ? 0.25 : 0.05;
    _gain += (desired - _gain) * smoothing;
    if ((_gain - 1.0).abs() < 1e-4) {
      _gain = 1.0;
      return frame;
    }
    final output = Float32List(frame.length);
    for (var i = 0; i < frame.length; i++) {
      output[i] = (frame[i] * _gain).clamp(-1.0, 1.0);
    }
    return output;
  }
}

/// 人声触发的自动录音控制器。
final class AutoRecorder implements RecorderController {
  /// 创建自动录音器。
  ///
  /// [minFreeBytes] 为磁盘剩余空间的暂停阈值；[onError] 用于观测内部捕获的异常
  /// （写盘失败、打开文件失败等），所有异常都在内部处理，不会向外抛出。
  AutoRecorder({
    required this._source,
    required this._vad,
    required this._writer,
    required this._recordings,
    required this._diskSpace,
    required this._dataDir,
    this.config = const RecorderConfig(),
    this.minFreeBytes = 100 * 1024 * 1024,
    this.liveTranscriber,
    this.onError,
  }) {
    _frameSize = _vad.frameSize;
    _carry = Float32List(_frameSize);
    _debounceSamples = config.samplesOf(config.triggerDebounce);
    _preRollSamplesLimit = config.samplesOf(config.preRoll);
    _silenceSamplesLimit = config.samplesOf(config.silenceTimeout);
    _maxSegmentSamples = config.samplesOf(config.maxSegment);
    _tailKeepSamples = config.samplesOf(config.tailKeep);
    _gainNormalizer = SpeechGainNormalizer(
      targetDbfs: config.gainTargetDbfs,
      maxGainDb: config.maxGainDb,
      noiseGateMarginDb: config.noiseGateMarginDb,
      noiseFloorDbfs: config.noiseFloorDbfs,
    );
    // 订阅随 LiveTranscriber.dispose 关流而结束（引擎收尾时释放），无需持有引用。
    liveTranscriber?.lines.listen((lines) {
      if (!_liveTranscriptController.isClosed) {
        _liveTranscriptController.add(lines);
      }
    });
  }

  final AudioFrameSource _source;
  final VoiceDetector _vad;
  final SegmentWriter _writer;
  final RecordingRepository _recordings;
  final DiskSpace _diskSpace;
  final String _dataDir;

  /// 录制中的实时转写器；null（实时字幕模型未安装）时没有实时字幕。
  final LiveTranscriber? liveTranscriber;

  /// 录音规则参数。
  final RecorderConfig config;

  /// 磁盘剩余空间低于该字节数时暂停监听。
  final int minFreeBytes;

  /// 内部捕获异常的观测回调；未提供时异常被静默吞掉（不崩溃）。
  final void Function(Object error, StackTrace stackTrace)? onError;

  late final int _frameSize;
  late final int _debounceSamples;
  late final int _preRollSamplesLimit;
  late final int _silenceSamplesLimit;
  late final int _maxSegmentSamples;
  late final int _tailKeepSamples;
  late final SpeechGainNormalizer _gainNormalizer;

  late Float32List _carry;
  var _carryLen = 0;

  final _statusController = StreamController<RecorderStatus>.broadcast(sync: true);
  final _levelController = StreamController<double>.broadcast(sync: true);
  // 实时转写流：有 LiveTranscriber 时转发其行（构造函数里接线），没有时
  // 是「永不发事件」的空流，界面显示纯波形形态。
  final _liveTranscriptController = StreamController<List<LiveUtterance>>.broadcast(sync: true);
  var _status = RecorderStatus.stopped;

  /// 距上次发出电平已累计的采样数（用于约 [levelInterval] 发一次）。
  var _samplesSinceLevel = 0;

  /// 单次采样的瞬时峰值，帧结束时取均方根。
  var _framePeak = 0.0;

  /// 电平发射间隔（采样数）：约 10 Hz，够界面画平滑波形且不刷屏。
  static const _levelInterval = 1600;

  var _active = false;
  StreamSubscription<Float32List>? _subscription;
  var _chain = Future<void>.value();

  /// 启动代次：每次 start 自增，stop 也自增以作废在途启动。
  var _generation = 0;

  /// 在途的 startListening（重复 start 复用它，保证幂等）。
  Future<void>? _starting;

  RecorderStopReason? _stopReason = RecorderStopReason.user;

  /// 最近一次停止的原因；未监听（含启动失败暂停）时为 null 或上次原因。
  RecorderStopReason? get stopReason => _stopReason;

  /// 自本次监听开始以来已路由的采样总数（按帧粒度）。
  var _totalAbs = 0;

  /// 最后一次人声帧结束位置的绝对采样下标。
  var _lastSpeechEndAbs = 0;

  /// 触发前的连续人声采样数。
  var _consecutiveSpeechSamples = 0;

  final _preRollQueue = ListQueue<Float32List>();
  var _preRollSampleCount = 0;

  var _recording = false;
  String? _segmentId;
  String? _segmentPath;
  var _segmentSamples = 0;
  var _segmentStartAbs = 0;
  DateTime? _segmentStartedAtWall;

  @override
  RecorderStatus get current => _status;

  @override
  Stream<RecorderStatus> get status => _statusController.stream;

  @override
  Stream<double> get levels => _levelController.stream;

  @override
  Stream<List<LiveUtterance>> get liveTranscript => _liveTranscriptController.stream;

  static const _listeningStatus = RecorderStatus(phase: RecorderPhase.listening);

  @override
  Future<void> startListening() {
    if (_active) {
      return Future<void>.value();
    }
    final inFlight = _starting;
    if (inFlight != null) {
      return inFlight;
    }
    late final Future<void> tracked;
    tracked = _startListening().whenComplete(() {
      if (identical(_starting, tracked)) {
        _starting = null;
      }
    });
    _starting = tracked;
    return tracked;
  }

  Future<void> _startListening() async {
    final generation = ++_generation;
    _stopReason = null;
    echoLog('录音', '开始监听');
    final free = await _freeBytes();
    if (generation != _generation) {
      return; // 启动已被 stop 作废：不要用暂停 / 监听覆盖 stopped。
    }
    if (free != null && free < minFreeBytes) {
      echoLog(
        '录音',
        '磁盘剩余空间不足，暂停监听'
            '（剩余 ${(free / 1024 / 1024).round()} MB，阈值 ${(minFreeBytes / 1024 / 1024).round()} MB）',
      );
      _setStatus(
        RecorderStatus(
          phase: RecorderPhase.paused,
          pauseReason: '磁盘剩余空间不足（剩余 $free 字节，低于阈值 $minFreeBytes 字节）',
        ),
      );
      return;
    }
    _resetSession();
    final Stream<Float32List> stream;
    try {
      stream = await _source.start();
    } catch (error, stackTrace) {
      if (generation != _generation) {
        return; // stop 已接管，启动失败不再把状态改成暂停。
      }
      _reportError(error, stackTrace);
      echoLog('录音', '音频源启动失败：$error');
      // 启动失败也要走统一收尾：设备可能已被部分打开，stop 尽力释放；
      // 之后允许用户 / 看门狗再次 start。
      await _detachSource();
      _setStatus(
        RecorderStatus(
          phase: RecorderPhase.paused,
          pauseReason: '$kAudioStartFailedPausePrefix：$error',
        ),
      );
      return;
    }
    if (generation != _generation) {
      // 源已启动但用户已经 stop：把刚打开的源关掉，不进入 listening。
      echoLog('录音', '启动已取消，关闭刚打开的音频源');
      try {
        await _source.stop();
      } catch (error, stackTrace) {
        _reportError(error, stackTrace);
      }
      return;
    }
    _active = true;
    _setStatus(_listeningStatus);
    _subscription = stream.listen(
      (chunk) {
        _enqueueChunk(chunk);
      },
      onDone: () {
        _chain = _chain.then((_) => _onSourceDone());
      },
      onError: (Object error, StackTrace stackTrace) {
        _chain = _chain.then((_) => _onSourceError(error, stackTrace));
      },
    );
  }

  @override
  Future<void> stopListening() async {
    // 先作废在途启动，并等它收尾（若源已经打开，由启动协程负责关掉）。
    _generation++;
    final inFlight = _starting;
    if (inFlight != null) {
      try {
        await inFlight;
      } catch (error, stackTrace) {
        _reportError(error, stackTrace);
      }
    }
    _stopReason = RecorderStopReason.user;
    if (!_active) {
      _setStatus(RecorderStatus.stopped);
      return;
    }
    echoLog('录音', '主动停止监听');
    _active = false;
    await _detachSource();
    await _chain;
    if (_recording) {
      await _closeSegment(keepSamples: _keepSamplesFor());
    }
    _emitZeroLevel();
    _setStatus(RecorderStatus.stopped);
  }

  @override
  Future<void> finishSegment() async {
    if (!_active || !_recording) {
      return;
    }
    // 先等在途帧处理完（与 stopListening 同样的排队语义）：期间片段可能
    // 已因静音超时 / 写盘失败自行结束，复查 _recording 再收尾。
    await _chain;
    if (!_active || !_recording) {
      return;
    }
    echoLog('录音', '手动结束当前片段 ${echoShortId(_segmentId!)}');
    await _endSegment();
  }

  // ---------------------------------------------------------------------------
  // 实时电平
  // ---------------------------------------------------------------------------

  /// 逐帧累计峰值，每 [levelInterval] 采样发出一次归一化电平（0..1）。
  void _trackLevel(Float32List frame) {
    for (final sample in frame) {
      final magnitude = sample.abs();
      if (magnitude > _framePeak) {
        _framePeak = magnitude;
      }
    }
    _samplesSinceLevel += frame.length;
    if (_samplesSinceLevel < _levelInterval) {
      return;
    }
    final level = _framePeak.clamp(0.0, 1.0);
    _framePeak = 0.0;
    _samplesSinceLevel = 0;
    _levelController.add(level);
  }

  /// 停止 / 暂停监听时归零波形。
  void _emitZeroLevel() {
    _framePeak = 0.0;
    _samplesSinceLevel = 0;
    _levelController.add(0.0);
  }

  // ---------------------------------------------------------------------------
  // 采样流处理
  // ---------------------------------------------------------------------------

  void _enqueueChunk(Float32List chunk) {
    final next = _chain.then((_) => _processChunk(chunk));
    _chain = next.catchError((Object error, StackTrace stackTrace) {
      _reportError(error, stackTrace);
    });
  }

  Future<void> _processChunk(Float32List chunk) async {
    var offset = 0;
    while (offset < chunk.length && _active) {
      final take = math.min(_frameSize - _carryLen, chunk.length - offset);
      _carry.setRange(_carryLen, _carryLen + take, chunk, offset);
      _carryLen += take;
      offset += take;
      if (_carryLen == _frameSize) {
        await _onFrame(Float32List.fromList(_carry));
        _carryLen = 0;
      }
    }
  }

  Future<void> _onFrame(Float32List frame) async {
    if (!_active) {
      return;
    }
    final speech = _vad.isSpeech(frame);
    // 落盘前做电平归一化：只在 VAD 判为人声且高出底噪门限时放大。
    final output = config.autoGain ? _gainNormalizer.process(frame, isSpeech: speech) : frame;
    final frameEndAbs = _totalAbs + _frameSize;
    _totalAbs = frameEndAbs;
    _trackLevel(frame);

    if (!_recording) {
      _bufferPreRoll(output);
      if (speech) {
        _lastSpeechEndAbs = frameEndAbs;
        _consecutiveSpeechSamples += _frameSize;
        if (_consecutiveSpeechSamples >= _debounceSamples) {
          await _startSegment();
        }
      } else {
        _consecutiveSpeechSamples = 0;
      }
      return;
    }

    if (speech) {
      _lastSpeechEndAbs = frameEndAbs;
    }
    final written = await _write(output);
    if (!written) {
      return; // 写盘失败已在 _write 内收尾。
    }
    if (_totalAbs - _lastSpeechEndAbs >= _silenceSamplesLimit) {
      await _endSegment();
      return;
    }
    if (_segmentSamples >= _maxSegmentSamples) {
      await _rollOver();
    }
  }

  /// 把一帧送入预录环形缓冲（ListQueue 实现），只保留最近 preRoll 的采样
  /// （不超过上限的最大帧整数倍）。
  void _bufferPreRoll(Float32List frame) {
    _preRollQueue.addLast(frame);
    _preRollSampleCount += frame.length;
    while (_preRollQueue.length > 1 && _preRollSampleCount > _preRollSamplesLimit) {
      _preRollSampleCount -= _preRollQueue.removeFirst().length;
    }
  }

  void _discardPreRoll() {
    _preRollQueue.clear();
    _preRollSampleCount = 0;
  }

  // ---------------------------------------------------------------------------
  // 片段生命周期
  // ---------------------------------------------------------------------------

  Future<void> _startSegment() async {
    if (!await _ensureDiskForNewSegment()) {
      return;
    }
    final id = Recording.idFor(clock.now());
    final String path;
    try {
      path = await _writer.open(id);
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
      _discardPreRoll();
      _consecutiveSpeechSamples = 0;
      return;
    }
    final now = clock.now();
    final preRollFrames = List<Float32List>.of(_preRollQueue);
    final preRollSamples = _preRollSampleCount;
    _discardPreRoll();
    _recording = true;
    _segmentId = id;
    _segmentPath = path;
    _segmentSamples = 0;
    _segmentStartAbs = _totalAbs - preRollSamples;
    _segmentStartedAtWall = now.subtract(
      Duration(microseconds: preRollSamples * Duration.microsecondsPerSecond ~/ config.sampleRate),
    );
    _vad.reset();
    liveTranscriber?.reset();
    _setStatus(_recordingStatus);
    echoLog(
      '录音',
      '人声触发，开始片段 ${echoShortId(id)}（含预录 ${preRollSamples * Duration.millisecondsPerSecond ~/ config.sampleRate}ms）',
    );
    for (final frame in preRollFrames) {
      if (!await _write(frame)) {
        return; // 写盘失败已在 _write 内收尾。
      }
    }
  }

  Future<void> _endSegment() async {
    await _closeSegment(keepSamples: _keepSamplesFor());
    _setStatus(_listeningStatus);
  }

  /// 达到单段最长时间：结束当前片段（带尾部裁剪），立即无缝开新片段。
  Future<void> _rollOver() async {
    echoLog('录音', '单段超时，切段 ${echoShortId(_segmentId!)}');
    await _closeSegment(keepSamples: _keepSamplesFor());
    if (!_active) {
      return;
    }
    if (!await _ensureDiskForNewSegment()) {
      return;
    }
    final id = Recording.idFor(clock.now());
    final String path;
    try {
      path = await _writer.open(id);
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
      _setStatus(_listeningStatus);
      return;
    }
    _recording = true;
    _segmentId = id;
    _segmentPath = path;
    _segmentSamples = 0;
    _segmentStartAbs = _totalAbs;
    _segmentStartedAtWall = clock.now();
    _vad.reset();
    liveTranscriber?.reset();
    _setStatus(_recordingStatus);
  }

  /// 结束当前片段：截断尾部静音到 [keepSamples]，片段落库（keep 为 0 表示整段无有效人声，丢弃）。
  Future<void> _closeSegment({
    required int keepSamples,
    ProcessingStatus status = ProcessingStatus.recorded,
    String? error,
  }) async {
    final id = _segmentId!;
    final startedAt = _segmentStartedAtWall!;
    final path = _segmentPath!;
    final samples = _segmentSamples;
    _recording = false;
    _segmentId = null;
    _segmentPath = null;
    _segmentStartedAtWall = null;
    _consecutiveSpeechSamples = 0;
    _discardPreRoll();
    // 片段结束：清空实时字幕（回到监听/停止后界面不再显示上一段的字）。
    if (!_liveTranscriptController.isClosed) {
      _liveTranscriptController.add(const []);
    }

    final keep = math.max(0, math.min(keepSamples, samples));
    try {
      await _writer.closeAndTruncate(keep);
    } catch (closeError, stackTrace) {
      _reportError(closeError, stackTrace);
      error = error == null ? '关闭写盘失败：$closeError' : '$error；关闭写盘失败：$closeError';
    }
    if (keep <= 0) {
      echoLog('录音', '片段 ${echoShortId(id)} 结束：无有效人声，整段丢弃');
      return;
    }
    final recording = Recording(
      id: id,
      startedAt: startedAt,
      duration: Duration(microseconds: keep * Duration.microsecondsPerSecond ~/ config.sampleRate),
      rawPath: path,
      status: status,
      error: error,
    );
    try {
      await _recordings.upsert(recording);
    } catch (upsertError, stackTrace) {
      _reportError(upsertError, stackTrace);
    }
    final statusLabel = status == ProcessingStatus.failed
        ? 'failed；原因：${error ?? '未知'}'
        : 'recorded';
    echoLog(
      '录音',
      '片段 ${echoShortId(id)} 结束：保留 '
          '${(keep / config.sampleRate).toStringAsFixed(1)}s（状态 $statusLabel）',
    );
  }

  /// 结束片段时应保留的采样数：最后一次人声结束位置 + min(其后的静音, tailKeep)。
  /// 当前片段内没有出现过人声时返回 0（整段丢弃）。
  int _keepSamplesFor() {
    final lastSpeechOffset = _lastSpeechEndAbs - _segmentStartAbs;
    if (lastSpeechOffset <= 0) {
      return 0;
    }
    final silence = _totalAbs - _lastSpeechEndAbs;
    final keep = lastSpeechOffset + math.min<int>(silence, _tailKeepSamples);
    return math.min(keep, _segmentSamples);
  }

  Future<bool> _write(Float32List frame) async {
    _segmentSamples += frame.length;
    try {
      await _writer.write(frame);
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
      await _closeSegment(
        keepSamples: _segmentSamples,
        status: ProcessingStatus.failed,
        error: '写盘失败：$error',
      );
      _setStatus(_listeningStatus);
      return false;
    }
    // 只转写已成功写盘的帧：实时字幕与片段文件内容保持一致。
    // 实时识别故障不能中断录音：独立 try，失败时只停掉字幕。
    try {
      liveTranscriber?.push(frame);
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
    }
    return true;
  }

  // ---------------------------------------------------------------------------
  // 磁盘与暂停
  // ---------------------------------------------------------------------------

  /// 开新片段（触发或切段）前的磁盘检查；空间不足时结束当前片段并暂停监听。
  Future<bool> _ensureDiskForNewSegment() async {
    final free = await _freeBytes();
    if (free == null || free >= minFreeBytes) {
      return true;
    }
    if (_recording) {
      await _closeSegment(keepSamples: _keepSamplesFor());
    }
    await _pauseListening('磁盘剩余空间不足（剩余 $free 字节，低于阈值 $minFreeBytes 字节）');
    return false;
  }

  /// 返回数据目录所在卷的剩余字节数；查询失败时返回 null（不阻塞录音）。
  Future<int?> _freeBytes() async {
    try {
      return await _diskSpace.freeBytes(_dataDir);
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
      return null;
    }
  }

  Future<void> _pauseListening(String reason) async {
    echoLog('录音', '暂停监听：$reason');
    _active = false;
    await _detachSource();
    _emitZeroLevel();
    _setStatus(RecorderStatus(phase: RecorderPhase.paused, pauseReason: reason));
  }

  /// 释放音频源：先摘掉订阅（不再收帧 / 不再触发 done、error），再尽力关闭
  /// 底层源。任一步失败只上报，不阻断收尾（否则状态机会卡在旧音源上）。
  Future<void> _detachSource() async {
    final subscription = _subscription;
    _subscription = null;
    try {
      await subscription?.cancel();
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
    }
    try {
      await _source.stop();
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
    }
  }

  // ---------------------------------------------------------------------------
  // 输入流收尾
  // ---------------------------------------------------------------------------

  /// 输入源结束（如麦克风被系统掐断）：收尾当前片段并进入 paused。
  ///
  /// 这不是用户主动停止，发 `paused` + [kAudioInterruptedPausePrefix]，让上层
  /// 看门狗 / 前台服务按退避重建；用户 stop 后迟到的 onDone 不能把 stopped
  /// 改写成 paused，也不能改写 [stopReason]。
  Future<void> _onSourceDone() async {
    if (!_active) {
      return;
    }
    _active = false;
    _stopReason = RecorderStopReason.sourceDone;
    echoLog('录音', '音频输入结束，收尾并暂停监听');
    await _detachSource();
    if (_recording) {
      await _closeSegment(keepSamples: _keepSamplesFor());
    }
    _emitZeroLevel();
    _setStatus(
      RecorderStatus(
        phase: RecorderPhase.paused,
        pauseReason: '$kAudioInterruptedPausePrefix：音频输入已结束',
      ),
    );
  }

  /// 输入源出错：收尾当前片段并进入 paused，异常只上报不崩溃。
  ///
  /// 与 [_onSourceDone] 一样先走 [_detachSource] 释放旧音源，避免设备一直被
  /// 占着导致下一次 start 失败。
  Future<void> _onSourceError(Object error, StackTrace stackTrace) async {
    if (!_active) {
      return;
    }
    _active = false;
    _stopReason = RecorderStopReason.sourceError;
    echoLog('录音', '音频输入出错，收尾并暂停监听：$error');
    _reportError(error, stackTrace);
    await _detachSource();
    if (_recording) {
      await _closeSegment(keepSamples: _keepSamplesFor());
    }
    _emitZeroLevel();
    _setStatus(
      RecorderStatus(
        phase: RecorderPhase.paused,
        pauseReason: '$kAudioInterruptedPausePrefix：$error',
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 状态与杂项
  // ---------------------------------------------------------------------------

  RecorderStatus get _recordingStatus => RecorderStatus(
    phase: RecorderPhase.recording,
    currentRecordingId: _segmentId,
    segmentStartedAt: _segmentStartedAtWall,
  );

  void _setStatus(RecorderStatus status) {
    _status = status;
    _statusController.add(status);
  }

  void _resetSession() {
    _vad.reset();
    _carryLen = 0;
    _totalAbs = 0;
    _lastSpeechEndAbs = 0;
    _consecutiveSpeechSamples = 0;
    _framePeak = 0.0;
    _samplesSinceLevel = 0;
    _recording = false;
    _segmentId = null;
    _segmentPath = null;
    _segmentSamples = 0;
    _segmentStartAbs = 0;
    _segmentStartedAtWall = null;
    _discardPreRoll();
    _gainNormalizer.reset();
  }

  void _reportError(Object error, StackTrace stackTrace) {
    final handler = onError;
    if (handler != null) {
      handler(error, stackTrace);
    }
  }
}
