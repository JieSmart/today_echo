/// 回归 #8：启动恢复监听后托盘才创建，托盘相位必须从录音器当前状态基线，
/// 否则菜单显示「开始监听」，点下去实际是 stopListening。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/platform/desktop/desktop_shell.dart';

/// 只提供当前状态与状态流的录音器替身（托盘初始化不触碰麦克风）。
final class _StubRecorder implements RecorderController {
  _StubRecorder(this._current);

  RecorderStatus _current;
  final _statuses = StreamController<RecorderStatus>.broadcast();

  @override
  RecorderStatus get current => _current;

  @override
  Stream<RecorderStatus> get status => _statuses.stream;

  @override
  Stream<double> get levels => const Stream.empty();

  @override
  Stream<List<LiveUtterance>> get liveTranscript => const Stream.empty();

  @override
  Future<void> startListening() async {}

  @override
  Future<void> stopListening() async {}

  @override
  Future<void> finishSegment() async {}

  void emit(RecorderStatus status) {
    _current = status;
    _statuses.add(status);
  }
}

TrayController _trayFor(RecorderController recorder) {
  Future<void> noop() async {}
  return TrayController(
    recorder: recorder,
    onOpenMainWindow: noop,
    onToggleListening: noop,
    onStopRecording: noop,
    onSummarizeToday: noop,
    onQuit: noop,
  );
}

void main() {
  test('回归#8：录音器已 listening 时创建托盘，相位/菜单直接对齐', () {
    final recorder = _StubRecorder(const RecorderStatus(phase: RecorderPhase.listening));
    final tray = _trayFor(recorder);

    expect(tray.phase, RecorderPhase.listening);
    final toggle = trayMenuSpecs(
      phase: tray.phase,
      labels: tray.labels,
    ).firstWhere((spec) => spec.key == TrayActionKeys.toggleListening);
    expect(toggle.label, '停止监听', reason: '已监听时菜单必须是「停止监听」');
  });

  test('回归#8：录音中创建托盘同样对齐', () {
    final recorder = _StubRecorder(const RecorderStatus(phase: RecorderPhase.recording));
    final tray = _trayFor(recorder);
    expect(tray.phase, RecorderPhase.recording);
  });
}
