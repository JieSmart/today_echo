/// 桌面（macOS）侧的录音控制器：引擎直接跑在主 isolate。
///
/// macOS 没有前台服务约束，常驻的是主 isolate 本身；引擎按需装配，
/// 设置变化（静音超时 / 磁盘阈值）后通过 [rebuildEngine] 重建。
///
/// 音源活性看门狗：macOS 上默认输入设备可能随外接显示器熄灭而断流
///（如走显示器麦克风），断流时既无错误也无结束事件，而录音状态机的
/// 静音超时按采样点数累计——没有帧就永远走不到超时分支，会整夜卡在
/// 录音态并持有防休眠断言。控制器层以电平事件（帧在流约 10 Hz）为
/// 心跳：监听 / 录音中超过 [stallThreshold] 无任何帧即重建引擎（收尾
/// 当前片段、回到监听态），连续停滞按指数退避到 [stallBackoffCap]
/// 封顶，帧恢复即归零；音频源启动失败的暂停同样纳入退避重试，设备
/// 恢复（如显示器点亮）后自动回到监听。输入流异常结束（麦克风被系统
/// 掐断等）进入 stopped 时也按 [interruptRetryDelays] 退避重建，仅当
/// 用户意图仍是监听；用户主动 stop 不会复活录音。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';

import 'recording_engine.dart';

/// 包装一套可重建的录音引擎，实现 [RecorderController]。
final class DesktopRecorderController implements RecorderController {
  DesktopRecorderController({
    required this._engineFactory,
    this._onError,
    this.stallThreshold = const Duration(seconds: 15),
    this.stallBackoffCap = const Duration(minutes: 5),
    this.stallTickInterval = const Duration(seconds: 1),
    this.interruptRetryDelays = const [
      Duration(seconds: 1),
      Duration(seconds: 2),
      Duration(seconds: 5),
    ],
  });

  final Future<RecordingEngine> Function() _engineFactory;
  final void Function(Object error, StackTrace stackTrace)? _onError;

  /// 判定音源停滞的无帧时长（正常帧流下电平事件约 10 Hz，余量充足）。
  final Duration stallThreshold;

  /// 连续停滞重建引擎的最小间隔（指数退避封顶），防止设备不可用时空转重试。
  final Duration stallBackoffCap;

  /// 看门狗巡检周期。
  final Duration stallTickInterval;

  /// 输入流异常结束后的重建退避序列（按失败次数取，最后一项为上限）。
  final List<Duration> interruptRetryDelays;

  RecordingEngine? _engine;
  StreamSubscription<RecorderStatus>? _subscription;
  StreamSubscription<double>? _levelSubscription;
  StreamSubscription<List<LiveUtterance>>? _liveSubscription;
  final _statusController = StreamController<RecorderStatus>.broadcast();
  // 电平流：无引擎时立即给出 0（界面据此清空波形），有引擎时转发引擎的电平。
  final _levelController = StreamController<double>.broadcast();
  // 实时转写流：有引擎时转发引擎的流式识别行，无引擎时不发事件。
  final _liveTranscriptController = StreamController<List<LiveUtterance>>.broadcast();
  RecorderStatus _current = RecorderStatus.stopped;
  var _rebuilding = false;

  /// 引擎装配 / 启动代次：stop 自增以作废在途启动，避免延迟完成的
  /// start 在用户停止后把麦克风重新打开。
  var _generation = 0;
  Future<void>? _starting;

  /// 用户当前是否想要监听（停止后为 false）：防止看门狗在用户停止后
  /// 重建引擎「复活」录音。
  var _wantEngine = false;

  Timer? _stallTimer;
  DateTime _lastLevelAt = DateTime.now();
  int _stallStrikes = 0;

  /// 输入流异常停止后的连续自愈次数与下次允许重建的时刻。
  int _interruptStrikes = 0;
  DateTime? _nextInterruptRetryAt;

  @override
  RecorderStatus get current => _current;

  @override
  Stream<RecorderStatus> get status => _statusController.stream;

  @override
  Stream<double> get levels => _levelController.stream;

  @override
  Stream<List<LiveUtterance>> get liveTranscript => _liveTranscriptController.stream;

  /// 是否持有引擎（监听中 / 暂停中为 true）。
  bool get hasEngine => _engine != null;

  @override
  Future<void> startListening() {
    EchoLog.verbose(
      EchoTag.recorder,
      '桌面开始监听请求（当前 ${_current.phase.name}、引擎=${_engine != null ? '有' : '无'}、'
      '重建中=$_rebuilding）',
    );
    _wantEngine = true;
    _interruptStrikes = 0;
    _nextInterruptRetryAt = null;
    if (_engine != null) {
      // 已在监听；暂停态（如磁盘不足恢复后）重试时重建引擎以重新检查。
      if (_current.phase == RecorderPhase.paused && !_rebuilding) {
        EchoLog.debug(EchoTag.recorder, '暂停态下重新开始监听，重建引擎');
        return rebuildEngine();
      }
      final reason = _engine!.recorder.stopReason;
      if (_current.phase == RecorderPhase.stopped &&
          reason != null &&
          reason != RecorderStopReason.user &&
          !_rebuilding) {
        // 异常停止后的退避窗口里用户主动点了开始：不用等看门狗，立刻重建。
        EchoLog.debug(EchoTag.recorder, '异常停止（${reason.name}）后用户重新开始，立即重建引擎');
        return rebuildEngine();
      }
      EchoLog.verbose(EchoTag.recorder, '已有引擎，开始监听请求为空操作');
      return Future<void>.value();
    }
    if (_rebuilding) {
      EchoLog.verbose(EchoTag.recorder, '引擎重建中，忽略重复的开始监听请求');
      return Future<void>.value();
    }
    final inFlight = _starting;
    if (inFlight != null) {
      return inFlight;
    }
    late final Future<void> tracked;
    tracked = _startEngine().whenComplete(() {
      if (identical(_starting, tracked)) {
        _starting = null;
      }
    });
    _starting = tracked;
    return tracked;
  }

  @override
  Future<void> stopListening() async {
    EchoLog.info(EchoTag.recorder, '桌面停止监听（当前 ${_current.phase.name}）');
    _wantEngine = false;
    _generation++;
    _interruptStrikes = 0;
    _nextInterruptRetryAt = null;
    final inFlight = _starting;
    if (inFlight != null) {
      EchoLog.debug(EchoTag.recorder, '停止时仍有在途启动，先让引擎作废并等待收尾');
      // 已装配但还在启动中的引擎：立刻让引擎侧作废在途启动（AutoRecorder
      // 的启动代次），别等 source.start() 返回后才关麦克风。
      final pendingEngine = _engine;
      if (pendingEngine != null) {
        try {
          await pendingEngine.recorder.stopListening();
        } catch (error, stackTrace) {
          EchoLog.error(EchoTag.recorder, '作废在途启动时停止引擎失败', error, stackTrace);
          _onError?.call(error, stackTrace);
        }
      }
      // 等启动协程观察到代次失效并自行收尾，避免它在 teardown 之后才
      // 把引擎挂回来。
      try {
        await inFlight;
      } catch (error, stackTrace) {
        EchoLog.error(EchoTag.recorder, '等待在途启动收尾失败', error, stackTrace);
        _onError?.call(error, stackTrace);
      }
    }
    await _teardownEngine();
    _current = RecorderStatus.stopped;
    _statusController.add(RecorderStatus.stopped);
  }

  @override
  Future<void> finishSegment() async {
    EchoLog.verbose(EchoTag.recorder, '请求结束当前片段（引擎=${_engine == null ? '无' : '有'}）');
    // 无引擎（停止/暂停）时引擎侧本就是空操作，直接短路。
    await _engine?.recorder.finishSegment();
  }

  /// 设置变化后重建引擎（监听中会先收尾当前片段再以新配置启动）。
  Future<void> rebuildEngine() async {
    if (_engine == null || _rebuilding) {
      EchoLog.verbose(
        EchoTag.recorder,
        '忽略引擎重建（引擎=${_engine == null ? '无' : '有'}、重建中=$_rebuilding）',
      );
      return;
    }
    EchoLog.info(EchoTag.recorder, '重建录音引擎：先收尾当前片段');
    final watch = Stopwatch()..start();
    _rebuilding = true;
    try {
      await _teardownEngine();
      if (!_wantEngine) {
        EchoLog.debug(EchoTag.recorder, '重建期间用户已停止，不再启动新引擎');
        return;
      }
      await _startEngine();
      EchoLog.debug(EchoTag.recorder, '录音引擎重建完成（${watch.elapsedMilliseconds}ms）');
    } finally {
      _rebuilding = false;
    }
  }

  Future<void> _startEngine() async {
    final generation = ++_generation;
    if (!_wantEngine) {
      EchoLog.debug(EchoTag.recorder, '跳过启动引擎（用户已停止，第 $generation 代）');
      return;
    }
    EchoLog.info(EchoTag.recorder, '启动录音引擎（第 $generation 代）');
    final RecordingEngine engine;
    try {
      engine = await _engineFactory();
    } catch (error, stackTrace) {
      if (generation != _generation || !_wantEngine) {
        return; // 已被 stop 作废，不要覆盖 stopped / 报暂停。
      }
      EchoLog.error(EchoTag.recorder, '录音引擎装配失败（第 $generation 代）', error, stackTrace);
      _onError?.call(error, stackTrace);
      _current = RecorderStatus(phase: RecorderPhase.paused, pauseReason: '无法装配录音引擎：$error');
      _statusController.add(_current);
      return;
    }
    if (generation != _generation || !_wantEngine) {
      EchoLog.debug(EchoTag.recorder, '引擎装配完成时已被停止作废，释放未启动引擎');
      _disposeUnstartedEngine(engine);
      return;
    }
    _subscription = engine.recorder.status.listen((status) {
      final previous = _current;
      _current = status;
      if (previous.phase != status.phase) {
        final id = status.currentRecordingId;
        EchoLog.debug(
          EchoTag.recorder,
          '录音状态 ${previous.phase.name}→${status.phase.name}'
          '（原因 ${status.pauseReason ?? '无'}${id == null ? '' : '、片段 ${echoShortId(id)}'}）',
        );
      } else if (status.pauseReason != previous.pauseReason) {
        EchoLog.debug(
          EchoTag.recorder,
          '录音状态 ${status.phase.name} 原因变化：${status.pauseReason ?? '无'}',
        );
      }
      _statusController.add(status);
    });
    _levelSubscription = engine.recorder.levels.listen((level) {
      _levelController.add(level);
      // 暂停时引擎会补发 0 电平：它不能算「帧恢复」，否则会不断清掉
      // 中断/停滞退避，让重试被推迟或反复从头计数。只有真实非零帧才归零。
      if (level > 0) {
        _stallStrikes = 0;
        _interruptStrikes = 0;
        _nextInterruptRetryAt = null;
      }
      _lastLevelAt = DateTime.now();
    });
    _liveSubscription = engine.recorder.liveTranscript.listen((lines) {
      if (!_liveTranscriptController.isClosed) {
        _liveTranscriptController.add(lines);
      }
    });
    _engine = engine;
    // 心跳起点取引擎装配时刻：首次帧到达前也留满一个阈值的宽限。
    _lastLevelAt = DateTime.now();
    _stallTimer ??= Timer.periodic(stallTickInterval, (_) => _onStallTick());
    await engine.recorder.startListening();
    EchoLog.info(EchoTag.recorder, '录音引擎已启动（第 $generation 代，当前 ${_current.phase.name}）');
    if (generation != _generation || !_wantEngine) {
      // stop 在启动期间发生：AutoRecorder 已按代次取消，这里再收掉引擎。
      EchoLog.debug(EchoTag.recorder, '启动期间被停止，收掉刚启动的引擎（第 $generation 代）');
      await _teardownEngine();
    }
  }

  void _disposeUnstartedEngine(RecordingEngine engine) {
    try {
      engine.vad.dispose();
      engine.live?.dispose();
    } catch (error, stackTrace) {
      EchoLog.error(EchoTag.recorder, '释放未启动引擎失败', error, stackTrace);
      _onError?.call(error, stackTrace);
    }
  }

  Future<void> _teardownEngine() async {
    _stallTimer?.cancel();
    _stallTimer = null;
    final engine = _engine;
    if (engine == null) {
      EchoLog.verbose(EchoTag.recorder, '引擎收尾为空操作（无引擎）');
      return;
    }
    EchoLog.debug(EchoTag.recorder, '收尾录音引擎（当前 ${_current.phase.name}）');
    _engine = null;
    final subscription = _subscription;
    _subscription = null;
    await subscription?.cancel();
    final levelSubscription = _levelSubscription;
    _levelSubscription = null;
    await levelSubscription?.cancel();
    final liveSubscription = _liveSubscription;
    _liveSubscription = null;
    await liveSubscription?.cancel();
    await engine.recorder.stopListening();
    engine.vad.dispose();
    // 实时转写器随引擎释放；其关流会自然结束 AutoRecorder 内部的转发订阅。
    engine.live?.dispose();
    if (!_liveTranscriptController.isClosed) {
      _liveTranscriptController.add(const []);
    }
    _levelController.add(0.0);
  }

  /// 看门狗巡检：监听 / 录音中长时间无帧，或音频源启动失败 / 被系统中断的
  /// 暂停，按退避重建引擎。
  void _onStallTick() {
    if (_engine == null || _rebuilding) {
      return;
    }
    if (_current.phase == RecorderPhase.stopped && _wantEngine) {
      final reason = _engine!.recorder.stopReason;
      if (reason != null && reason != RecorderStopReason.user) {
        _scheduleInterruptRecovery(reason.name);
        return;
      }
    }
    // 音频输入被系统中断：AutoRecorder 现在发 paused（而不是 stopped），
    // 与异常停止共用同一套退避重建，用户 stop 时 _wantEngine=false 不会走到这里。
    final pauseReason = _current.pauseReason;
    if (_current.phase == RecorderPhase.paused &&
        (pauseReason?.startsWith(kAudioInterruptedPausePrefix) ?? false)) {
      _scheduleInterruptRecovery(pauseReason!);
      return;
    }
    final retryablePause =
        _current.phase == RecorderPhase.paused &&
        (pauseReason?.startsWith(kAudioStartFailedPausePrefix) ?? false);
    if (_current.phase != RecorderPhase.listening &&
        _current.phase != RecorderPhase.recording &&
        !retryablePause) {
      return;
    }
    final sinceLast = DateTime.now().difference(_lastLevelAt);
    // 退避按连续停滞次数指数拉长（第 n 次停滞须等 threshold * 2^n），
    // 封顶 [stallBackoffCap]；任一帧到达即归零。
    var required = stallThreshold * (1 << _stallStrikes.clamp(0, 20));
    if (required > stallBackoffCap) {
      required = stallBackoffCap;
    }
    if (sinceLast < required) {
      return;
    }
    _stallStrikes++;
    EchoLog.warning(
      EchoTag.recorder,
      '音源停滞 ${sinceLast.inSeconds} 秒无帧，重建引擎（第 $_stallStrikes 次，'
      '当前相位 ${_current.phase.name}）',
    );
    unawaited(rebuildEngine());
  }

  /// 输入流异常结束 / 被系统中断（不是用户主动 stop）且用户仍想监听：按
  /// [interruptRetryDelays] 退避重建引擎，避免麦克风被系统掐断后永久停住。
  void _scheduleInterruptRecovery(String reason) {
    final now = DateTime.now();
    final due = _nextInterruptRetryAt;
    if (due == null) {
      final delays = interruptRetryDelays;
      final delay = delays.isEmpty
          ? const Duration(seconds: 1)
          : delays[_interruptStrikes < delays.length ? _interruptStrikes : delays.length - 1];
      _nextInterruptRetryAt = now.add(delay);
      return;
    }
    if (now.isBefore(due)) {
      return;
    }
    _interruptStrikes++;
    _nextInterruptRetryAt = null;
    EchoLog.warning(EchoTag.recorder, '音频输入异常停止（$reason），按退避重建引擎（第 $_interruptStrikes 次）');
    unawaited(rebuildEngine());
  }

  /// 释放资源（测试用）。
  Future<void> dispose() async {
    EchoLog.info(EchoTag.recorder, '释放桌面录音控制器');
    _wantEngine = false;
    await _teardownEngine();
    await _statusController.close();
    await _levelController.close();
    await _liveTranscriptController.close();
  }
}
