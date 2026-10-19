/// PipelineOrchestrator 触发逻辑测试：
/// - 启动跑一次；
/// - recording → listening 触发；
/// - recording → stopped 不触发；
/// - 充电从 false 变 true 触发，重复 true 不触发；
/// - 磁盘兜底检查低于阈值时调用 onBelowThreshold。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/services/pipeline_orchestrator.dart';

/// 可编程的假录音控制器。
final class FakeRecorderController implements RecorderController {
  final _controller = StreamController<RecorderStatus>.broadcast();
  RecorderStatus _status = RecorderStatus.stopped;

  @override
  RecorderStatus get current => _status;

  @override
  Stream<RecorderStatus> get status => _controller.stream;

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
    _status = status;
    _controller.add(status);
  }
}

/// 可编程的假电源状态。
final class FakePowerState implements PowerState {
  final _controller = StreamController<bool>.broadcast();

  @override
  Future<bool> isCharging() async => false;

  @override
  Stream<bool> watchCharging() => _controller.stream;

  void emit(bool charging) => _controller.add(charging);
}

void main() {
  test('启动时触发一次后处理', () async {
    final recorder = FakeRecorderController();
    var calls = 0;
    final orchestrator = PipelineOrchestrator(recorder: recorder, pipeline: () async => calls++);
    await orchestrator.start();
    // 补跑是 fire-and-forget（不阻塞界面启动），泵完微任务再断言。
    await pumpEventQueue();
    expect(calls, 1);
    await orchestrator.stop();
  });

  test('recording → listening 触发，recording → stopped 不触发', () async {
    final recorder = FakeRecorderController();
    var calls = 0;
    final orchestrator = PipelineOrchestrator(recorder: recorder, pipeline: () async => calls++);
    await orchestrator.start();
    await pumpEventQueue();
    expect(calls, 1);

    recorder.emit(const RecorderStatus(phase: RecorderPhase.listening));
    recorder.emit(
      const RecorderStatus(phase: RecorderPhase.recording, currentRecordingId: 'seg-1'),
    );
    recorder.emit(const RecorderStatus(phase: RecorderPhase.listening));
    await pumpEventQueue();
    expect(calls, 2);

    recorder.emit(
      const RecorderStatus(phase: RecorderPhase.recording, currentRecordingId: 'seg-2'),
    );
    recorder.emit(RecorderStatus.stopped);
    await pumpEventQueue();
    expect(calls, 2);
    await orchestrator.stop();
  });

  test('插上电源触发，持续充电不重复触发', () async {
    final recorder = FakeRecorderController();
    final power = FakePowerState();
    var calls = 0;
    final orchestrator = PipelineOrchestrator(
      recorder: recorder,
      pipeline: () async => calls++,
      powerState: power,
    );
    await orchestrator.start();
    await pumpEventQueue();

    power.emit(false);
    await pumpEventQueue();
    expect(calls, 1);
    power.emit(true);
    await pumpEventQueue();
    expect(calls, 2);
    power.emit(true);
    await pumpEventQueue();
    expect(calls, 2);
    power.emit(false);
    power.emit(true);
    await pumpEventQueue();
    expect(calls, 3);
    await orchestrator.stop();
  });

  test('磁盘兜底：低于阈值时执行 onBelowThreshold', () async {
    int? reported;
    final watchdog = DiskWatchdog(
      diskSpace: const _FixedDiskSpace(100),
      dataDir: '/data',
      minFreeBytes: () async => 200,
      onBelowThreshold: (freeBytes) async => reported = freeBytes,
    );
    watchdog.start();
    await watchdog.check();
    expect(reported, 100);

    // 高于阈值不触发。
    reported = null;
    final ok = DiskWatchdog(
      diskSpace: const _FixedDiskSpace(300),
      dataDir: '/data',
      minFreeBytes: () async => 200,
      onBelowThreshold: (freeBytes) async => reported = freeBytes,
    );
    ok.start();
    await ok.check();
    expect(reported, isNull);
  });

  test('磁盘恢复：连续两次高于阈值后自动恢复监听', () async {
    var free = 100;
    var recovered = 0;
    final watchdog = DiskWatchdog(
      diskSpace: _MutableDiskSpace(() => free),
      dataDir: '/data',
      minFreeBytes: () async => 200,
      onBelowThreshold: (_) async {},
      onRecovered: (_) async => recovered++,
    );
    watchdog.start();
    await watchdog.check(); // 100 < 200：进入不足状态
    expect(watchdog.belowThreshold, isTrue);

    free = 300;
    await watchdog.check(); // 第一次回升：还不恢复（防抖动）
    expect(recovered, 0);
    await watchdog.check(); // 连续第二次：恢复
    expect(recovered, 1);
    expect(watchdog.belowThreshold, isFalse);
    watchdog.stop();
  });

  test('磁盘查询失败静默（不触发也不崩溃）', () async {
    final watchdog = DiskWatchdog(
      diskSpace: const _ThrowingDiskSpace(),
      dataDir: '/data',
      minFreeBytes: () async => 200,
      onBelowThreshold: (freeBytes) async => fail('不应触发'),
    );
    watchdog.start();
    await watchdog.check();
    watchdog.stop();
  });
}

final class _FixedDiskSpace implements DiskSpace {
  const _FixedDiskSpace(this.bytes);

  final int bytes;

  @override
  Future<int> freeBytes(String path) async => bytes;
}

/// 可变磁盘空间（测试「空间恢复后自动继续监听」）。
final class _MutableDiskSpace implements DiskSpace {
  _MutableDiskSpace(this._read);

  final int Function() _read;

  @override
  Future<int> freeBytes(String path) async => _read();
}

final class _ThrowingDiskSpace implements DiskSpace {
  const _ThrowingDiskSpace();

  @override
  Future<int> freeBytes(String path) async => throw StateError('无法查询');
}
