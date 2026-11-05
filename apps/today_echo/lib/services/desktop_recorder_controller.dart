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
/// 恢复（如显示器点亮）后自动回到监听。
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
  });

  final Future<RecordingEngine> Function() _engineFactory;
  final void Function(Object error, StackTrace stackTrace)? _onError;

  /// 判定音源停滞的无帧时长（正常帧流下电平事件约 10 Hz，余量充足）。
  final Duration stallThreshold;

  /// 连续停滞重建引擎的最小间隔（指数退避封顶），防止设备不可用时空转重试。
  final Duration stallBackoffCap;

  /// 看门狗巡检周期。
  final Duration stallTickInterval;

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

  /// 用户当前是否想要监听（停止后为 false）：防止看门狗在用户停止后
  /// 重建引擎「复活」录音。
  var _wantEngine = false;

  Timer? _stallTimer;
  DateTime _lastLevelAt = DateTime.now();
  int _stallStrikes = 0;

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
  Future<void> startListening() async {
    _wantEngine = true;
    if (_engine != null) {
      // 已在监听；暂停态（如磁盘不足恢复后）重试时重建引擎以重新检查。
      if (_current.phase == RecorderPhase.paused && !_rebuilding) {
        await rebuildEngine();
      }
      return;
    }
    await _startEngine();
  }

  @override
  Future<void> stopListening() async {
    _wantEngine = false;
    await _teardownEngine();
    _current = RecorderStatus.stopped;
    _statusController.add(RecorderStatus.stopped);
  }

  @override
  Future<void> finishSegment() async {
    // 无引擎（停止/暂停）时引擎侧本就是空操作，直接短路。
    await _engine?.recorder.finishSegment();
  }

  /// 设置变化后重建引擎（监听中会先收尾当前片段再以新配置启动）。
  Future<void> rebuildEngine() async {
    if (_engine == null || _rebuilding) {
      return;
    }
    _rebuilding = true;
    try {
      await _teardownEngine();
      if (!_wantEngine) {
        return;
      }
      await _startEngine();
    } finally {
      _rebuilding = false;
    }
  }

  Future<void> _startEngine() async {
    if (!_wantEngine) {
      return;
    }
    final RecordingEngine engine;
    try {
      engine = await _engineFactory();
    } catch (error, stackTrace) {
      _onError?.call(error, stackTrace);
      _current = RecorderStatus(phase: RecorderPhase.paused, pauseReason: '无法装配录音引擎：$error');
      _statusController.add(_current);
      return;
    }
    _subscription = engine.recorder.status.listen((status) {
      _current = status;
      _statusController.add(status);
    });
    _levelSubscription = engine.recorder.levels.listen((level) {
      _levelController.add(level);
      _stallStrikes = 0;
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
  }

  Future<void> _teardownEngine() async {
    _stallTimer?.cancel();
    _stallTimer = null;
    final engine = _engine;
    if (engine == null) {
      return;
    }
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

  /// 看门狗巡检：监听 / 录音中长时间无帧，或音频源启动失败的暂停，
  /// 按指数退避重建引擎。
  void _onStallTick() {
    if (_engine == null || _rebuilding) {
      return;
    }
    final retryablePause =
        _current.phase == RecorderPhase.paused &&
        (_current.pauseReason?.startsWith(kAudioStartFailedPausePrefix) ?? false);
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
    echoLog(
      '录音',
      '音源停滞 ${(sinceLast.inSeconds)} 秒无帧，重建引擎（第 $_stallStrikes 次，'
          '下次最快 $required 后）',
    );
    unawaited(rebuildEngine());
  }

  /// 释放资源（测试用）。
  Future<void> dispose() async {
    _wantEngine = false;
    await _teardownEngine();
    await _statusController.close();
    await _levelController.close();
    await _liveTranscriptController.close();
  }
}
