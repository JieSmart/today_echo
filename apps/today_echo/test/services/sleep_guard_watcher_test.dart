/// 休眠守护测试：录音中 acquire、回到监听 / 停止 release、异常不外抛。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/services/sleep_guard_watcher.dart';

final class FakeSleepGuard implements SleepGuard {
  var acquired = 0;
  var released = 0;
  bool throwOnAcquire = false;

  @override
  Future<void> acquire(String reason) async {
    if (throwOnAcquire) {
      throw StateError('acquire failed');
    }
    acquired++;
  }

  @override
  Future<void> release() async => released++;
}

void main() {
  test('shouldHoldSleepAssertion：仅 recording 为 true', () {
    expect(
      shouldHoldSleepAssertion(
        const RecorderStatus(phase: RecorderPhase.recording, currentRecordingId: 'x'),
      ),
      isTrue,
    );
    for (final phase in RecorderPhase.values.where((p) => p != RecorderPhase.recording)) {
      expect(shouldHoldSleepAssertion(RecorderStatus(phase: phase)), isFalse, reason: '$phase');
    }
  });

  test('进入录音 acquire，回到监听 release，重复状态不重复调用', () async {
    final guard = FakeSleepGuard();
    final watcher = SleepGuardWatcher(guard);

    await watcher.observe(RecorderStatus.stopped);
    expect(guard.acquired, 0);

    await watcher.observe(RecorderStatus(phase: RecorderPhase.recording));
    expect(guard.acquired, 1);
    expect(watcher.holding, isTrue);

    await watcher.observe(RecorderStatus(phase: RecorderPhase.recording));
    expect(guard.acquired, 1);

    await watcher.observe(const RecorderStatus(phase: RecorderPhase.listening));
    expect(guard.released, 1);
    expect(watcher.holding, isFalse);
  });

  test('acquire 异常被 onError 观测，不外抛', () async {
    final guard = FakeSleepGuard()..throwOnAcquire = true;
    Object? observed;
    final watcher = SleepGuardWatcher(guard, onError: (e, _) => observed = e);
    await watcher.observe(RecorderStatus(phase: RecorderPhase.recording));
    expect(observed, isA<StateError>());
    expect(watcher.holding, isFalse);
  });
}
