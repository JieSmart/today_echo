/// 桌面（macOS）侧的录音控制器：引擎直接跑在主 isolate。
///
/// macOS 没有前台服务约束，常驻的是主 isolate 本身；引擎按需装配，
/// 设置变化（静音超时 / 磁盘阈值）后通过 [rebuildEngine] 重建。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';

import 'recording_engine.dart';

/// 包装一套可重建的录音引擎，实现 [RecorderController]。
final class DesktopRecorderController implements RecorderController {
  DesktopRecorderController({required this._engineFactory, this._onError});

  final RecordingEngine Function() _engineFactory;
  final void Function(Object error, StackTrace stackTrace)? _onError;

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
      await _startEngine();
    } finally {
      _rebuilding = false;
    }
  }

  Future<void> _startEngine() async {
    final RecordingEngine engine;
    try {
      engine = _engineFactory();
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
    _levelSubscription = engine.recorder.levels.listen(_levelController.add);
    _liveSubscription = engine.recorder.liveTranscript.listen((lines) {
      if (!_liveTranscriptController.isClosed) {
        _liveTranscriptController.add(lines);
      }
    });
    _engine = engine;
    await engine.recorder.startListening();
  }

  Future<void> _teardownEngine() async {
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

  /// 释放资源（测试用）。
  Future<void> dispose() async {
    await _teardownEngine();
    await _statusController.close();
    await _levelController.close();
    await _liveTranscriptController.close();
  }
}
