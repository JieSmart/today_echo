/// DesktopRecorderController 测试：假引擎驱动启停、暂停重试重建、设置重建、
/// 音源停滞看门狗（断流重建、退避、录音中收尾、暂停态甄别）。
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:echo_core/echo_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/services/desktop_recorder_controller.dart';
import 'package:today_echo/services/recording_engine.dart';

/// 阈值 VAD（永不触发录音，足够驱动状态机）。
final class ThresholdVad implements VoiceDetector {
  @override
  int get frameSize => 512;

  @override
  bool isSpeech(Float32List frame) => false;

  @override
  void reset() {}

  @override
  void dispose() {}
}

/// 恒判人声的 VAD（驱动状态机进入录音态）。
final class SpeechVad implements VoiceDetector {
  @override
  int get frameSize => 512;

  @override
  bool isSpeech(Float32List frame) => true;

  @override
  void reset() {}

  @override
  void dispose() {}
}

/// 可编程帧源：测试按需泵帧（512 采样/帧），不泵即模拟断流。
final class PumpFrameSource implements AudioFrameSource {
  final _controller = StreamController<Float32List>();

  @override
  int get sampleRate => 16000;

  @override
  Future<Stream<Float32List>> start() async => _controller.stream;

  @override
  Future<void> stop() async {}

  /// 泵入 [frames] 帧采样；默认静音，可指定幅度模拟真实非零电平。
  void pump(int frames, {double amplitude = 0}) {
    if (!_controller.isClosed) {
      final samples = Float32List(frames * 512);
      if (amplitude != 0) {
        samples.fillRange(0, samples.length, amplitude);
      }
      _controller.add(samples);
    }
  }

  /// 模拟麦克风被系统掐断：输入流自行结束。
  void end() {
    if (!_controller.isClosed) {
      unawaited(_controller.close());
    }
  }

  /// 模拟输入流读取失败。
  void fail(Object error) {
    if (!_controller.isClosed) {
      _controller.addError(error);
    }
  }
}

/// start 延迟完成、记录启停次数的源（复现「启动中立刻停止」竞态）。
final class DelayedStartSource implements AudioFrameSource {
  DelayedStartSource(this.delay);

  final Duration delay;
  final _controller = StreamController<Float32List>();
  var startCalls = 0;
  var stopCalls = 0;

  bool get isCollecting => _controller.hasListener;

  @override
  int get sampleRate => 16000;

  @override
  Future<Stream<Float32List>> start() async {
    startCalls++;
    await Future<void>.delayed(delay);
    return _controller.stream;
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    if (!_controller.isClosed) {
      // 启动尚未完成时还没有监听者，close() 的 future 不会完成。
      unawaited(_controller.close());
    }
  }
}

/// 轮询等待条件成立（最多 3 秒）。
Future<void> waitUntil(bool Function() condition, {String? label}) async {
  final sw = Stopwatch()..start();
  while (!condition()) {
    if (sw.elapsed > const Duration(seconds: 3)) {
      fail('等待条件超时${label == null ? '' : '：$label'}');
    }
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

/// start 即抛错的源（模拟音频设备不可用）。
final class ThrowingStartSource implements AudioFrameSource {
  @override
  int get sampleRate => 16000;

  @override
  Future<Stream<Float32List>> start() async => throw StateError('音频设备不存在');

  @override
  Future<void> stop() async {}
}

/// 记录收尾调用的写盘器。
final class RecordingWriter implements SegmentWriter {
  final List<String> closed = [];

  @override
  Future<String> open(String recordingId) async => '/mem/$recordingId.wav';

  @override
  Future<void> write(Float32List samples) async {}

  @override
  Future<void> closeAndTruncate(int keepSamples) async {
    closed.add('closed:$keepSamples');
  }
}

/// 可编程假音频源。
final class FakeFrameSource implements AudioFrameSource {
  @override
  int get sampleRate => 16000;

  @override
  Future<Stream<Float32List>> start() async => const Stream<Float32List>.empty();

  @override
  Future<void> stop() async {}
}

/// 内存写盘器（不会被用到：VAD 永不触发）。
final class MemoryWriter implements SegmentWriter {
  @override
  Future<String> open(String recordingId) async => '/mem/$recordingId.wav';

  @override
  Future<void> write(Float32List samples) async {}

  @override
  Future<void> closeAndTruncate(int keepSamples) async {}
}

/// 内存片段仓储。
final class MemoryRecordings implements RecordingRepository {
  @override
  Future<void> upsert(Recording recording) async {}

  @override
  Future<Recording?> byId(String id) async => null;

  @override
  Future<List<Recording>> byDay(DateTime day) async => const [];

  @override
  Future<List<Recording>> pending() async => const [];

  @override
  Future<List<Recording>> all() async => const [];

  @override
  Future<Set<DateTime>> recordedDaysOfMonth(int year, int month) async => const {};

  @override
  Future<List<Recording>> byTriage(Set<TriageStatus> statuses) async => const [];

  @override
  Future<List<Recording>> expiredTrash() async => const [];

  @override
  Stream<List<Recording>> watchDay(DateTime day) => const Stream.empty();

  @override
  Stream<List<Recording>> watchTriage(Set<TriageStatus> statuses) => const Stream.empty();

  @override
  Future<void> delete(String id) async {}
}

/// 可编程磁盘空间。
final class FakeDiskSpace implements DiskSpace {
  FakeDiskSpace(this.bytes);

  int bytes;

  @override
  Future<int> freeBytes(String path) async => bytes;
}

/// 实时转写替身：只做行流转发与释放记录。
final class FakeLive implements LiveTranscriber {
  final _controller = StreamController<List<LiveUtterance>>.broadcast();

  var disposed = false;

  @override
  Stream<List<LiveUtterance>> get lines => _controller.stream;

  @override
  void push(Float32List frame) {}

  @override
  void reset() {}

  @override
  void dispose() {
    disposed = true;
    unawaited(_controller.close());
  }

  void emit(List<LiveUtterance> lines) {
    if (!_controller.isClosed) {
      _controller.add(lines);
    }
  }
}

void main() {
  late FakeDiskSpace disk;
  late int factoryCalls;

  Future<RecordingEngine> engineFactory() async {
    factoryCalls++;
    return RecordingEngine(
      recorder: AutoRecorder(
        source: FakeFrameSource(),
        vad: ThresholdVad(),
        writer: MemoryWriter(),
        recordings: MemoryRecordings(),
        diskSpace: disk,
        dataDir: '/data',
      ),
      source: FakeFrameSource(),
      vad: ThresholdVad(),
    );
  }

  setUp(() {
    factoryCalls = 0;
    disk = FakeDiskSpace(1 << 40);
  });

  test('startListening → listening；重复调用不重建引擎', () async {
    await withClock(Clock.fixed(DateTime(2026, 10, 12, 9)), () async {
      final controller = DesktopRecorderController(engineFactory: engineFactory);
      await controller.startListening();
      expect(controller.current.phase, RecorderPhase.listening);
      expect(controller.hasEngine, isTrue);
      expect(factoryCalls, 1);

      await controller.startListening();
      expect(factoryCalls, 1);
      await controller.dispose();
    });
  });

  test('磁盘不足进入 paused；再次 startListening 重建并恢复', () async {
    await withClock(Clock.fixed(DateTime(2026, 10, 12, 9)), () async {
      disk.bytes = 1024; // 低于默认 100 MB 阈值。
      final controller = DesktopRecorderController(engineFactory: engineFactory);
      await controller.startListening();
      expect(controller.current.phase, RecorderPhase.paused);

      disk.bytes = 1 << 40;
      await controller.startListening();
      expect(controller.current.phase, RecorderPhase.listening);
      expect(factoryCalls, 2);
      await controller.dispose();
    });
  });

  test('stopListening → stopped 并释放引擎', () async {
    await withClock(Clock.fixed(DateTime(2026, 10, 12, 9)), () async {
      final controller = DesktopRecorderController(engineFactory: engineFactory);
      await controller.startListening();
      await controller.stopListening();
      expect(controller.current.phase, RecorderPhase.stopped);
      expect(controller.hasEngine, isFalse);
      expect(factoryCalls, 1);
      await controller.dispose();
    });
  });

  test('rebuildEngine：监听中重建（新引擎继续 listening）', () async {
    await withClock(Clock.fixed(DateTime(2026, 10, 12, 9)), () async {
      final controller = DesktopRecorderController(engineFactory: engineFactory);
      await controller.startListening();
      await controller.rebuildEngine();
      expect(controller.current.phase, RecorderPhase.listening);
      expect(factoryCalls, 2);
      await controller.dispose();
    });
  });

  test('引擎装配失败：进入 paused 并给出原因，不崩溃', () async {
    await withClock(Clock.fixed(DateTime(2026, 10, 12, 9)), () async {
      final errors = <Object>[];
      Future<RecordingEngine> throwingFactory() async {
        factoryCalls++;
        throw StateError('VAD 模型文件缺失');
      }

      final controller = DesktopRecorderController(
        engineFactory: throwingFactory,
        onError: (error, _) => errors.add(error),
      );
      await controller.startListening();
      expect(controller.current.phase, RecorderPhase.paused);
      expect(controller.current.pauseReason, contains('无法装配录音引擎'));
      expect(controller.current.pauseReason, contains('VAD 模型文件缺失'));
      expect(controller.hasEngine, isFalse);
      expect(errors, isNotEmpty);
      await controller.dispose();
    });
  });

  test('引擎装配失败后 stopListening 仍可正常停止', () async {
    await withClock(Clock.fixed(DateTime(2026, 10, 12, 9)), () async {
      Future<RecordingEngine> throwingFactory() async {
        throw StateError('boom');
      }

      final controller = DesktopRecorderController(engineFactory: throwingFactory);
      await controller.startListening();
      await controller.stopListening();
      expect(controller.current.phase, RecorderPhase.stopped);
      await controller.dispose();
    });
  });

  test('实时转写行经控制器转发；释放引擎时转写器随之释放并清屏', () async {
    await withClock(Clock.fixed(DateTime(2026, 10, 12, 9)), () async {
      final live = FakeLive();
      Future<RecordingEngine> liveEngineFactory() async {
        factoryCalls++;
        return RecordingEngine(
          recorder: AutoRecorder(
            source: FakeFrameSource(),
            vad: ThresholdVad(),
            writer: MemoryWriter(),
            recordings: MemoryRecordings(),
            diskSpace: disk,
            dataDir: '/data',
            liveTranscriber: live,
          ),
          source: FakeFrameSource(),
          vad: ThresholdVad(),
          live: live,
        );
      }

      final controller = DesktopRecorderController(engineFactory: liveEngineFactory);
      final events = <List<LiveUtterance>>[];
      final sub = controller.liveTranscript.listen(events.add);
      await controller.startListening();

      live.emit(const [LiveUtterance(speaker: 1, text: '你好', start: Duration.zero, partial: true)]);
      await Future<void>.delayed(Duration.zero);
      expect(events, hasLength(1));
      expect(events.single.single.text, '你好');

      await controller.stopListening();
      expect(live.disposed, isTrue);
      // teardown 补发的空表经异步广播流投递，需要一拍才到。
      await Future<void>.delayed(Duration.zero);
      expect(events.last, isEmpty);
      await sub.cancel();
      await controller.dispose();
    });
  });

  // ---------------------------------------------------------------------------
  // 音源停滞看门狗（短阈值驱动：停滞 200ms 判定、20ms 巡检、退避封顶 600ms）
  // ---------------------------------------------------------------------------

  /// 泵帧后等状态机的异步帧处理链走完（帧经微任务队列路由）。
  Future<void> flushFrames() async {
    for (var i = 0; i < 6; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
  }

  test('音源断流：监听中超过阈值无帧 → 重建引擎并保持监听', () async {
    await withClock(Clock.fixed(DateTime(2026, 10, 12, 9)), () async {
      final sources = <PumpFrameSource>[];
      Future<RecordingEngine> factory() async {
        factoryCalls++;
        final source = PumpFrameSource();
        sources.add(source);
        return RecordingEngine(
          recorder: AutoRecorder(
            source: source,
            vad: ThresholdVad(),
            writer: MemoryWriter(),
            recordings: MemoryRecordings(),
            diskSpace: disk,
            dataDir: '/data',
          ),
          source: source,
          vad: ThresholdVad(),
        );
      }

      final controller = DesktopRecorderController(
        engineFactory: factory,
        stallThreshold: const Duration(milliseconds: 200),
        stallBackoffCap: const Duration(milliseconds: 600),
        stallTickInterval: const Duration(milliseconds: 20),
      );
      await controller.startListening();
      sources.last.pump(20);
      await flushFrames();
      expect(controller.current.phase, RecorderPhase.listening);
      expect(factoryCalls, 1);

      // 停止泵帧（模拟断流）：阈值后重建，回到监听。
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(factoryCalls, 2);
      expect(controller.current.phase, RecorderPhase.listening);
      await controller.dispose();
    });
  });

  test('音源断流：录音中重建 → 当前片段收尾、回到监听', () async {
    await withClock(Clock.fixed(DateTime(2026, 10, 12, 9)), () async {
      final sources = <PumpFrameSource>[];
      final writer = RecordingWriter();
      Future<RecordingEngine> factory() async {
        factoryCalls++;
        final source = PumpFrameSource();
        sources.add(source);
        return RecordingEngine(
          recorder: AutoRecorder(
            source: source,
            vad: SpeechVad(),
            writer: writer,
            recordings: MemoryRecordings(),
            diskSpace: disk,
            dataDir: '/data',
          ),
          source: source,
          vad: SpeechVad(),
        );
      }

      final controller = DesktopRecorderController(
        engineFactory: factory,
        stallThreshold: const Duration(milliseconds: 200),
        stallBackoffCap: const Duration(milliseconds: 600),
        stallTickInterval: const Duration(milliseconds: 20),
      );
      await controller.startListening();
      // 恒人声 VAD：16 帧过触发防抖（0.5s）后进入录音。
      sources.last.pump(40);
      await flushFrames();
      expect(controller.current.phase, RecorderPhase.recording);

      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(factoryCalls, 2);
      expect(writer.closed, hasLength(1));
      expect(controller.current.phase, RecorderPhase.listening);
      await controller.dispose();
    });
  });

  test('磁盘不足暂停：无帧但不触发看门狗重建', () async {
    await withClock(Clock.fixed(DateTime(2026, 10, 12, 9)), () async {
      disk.bytes = 1024;
      final controller = DesktopRecorderController(
        engineFactory: engineFactory,
        stallThreshold: const Duration(milliseconds: 200),
        stallBackoffCap: const Duration(milliseconds: 600),
        stallTickInterval: const Duration(milliseconds: 20),
      );
      await controller.startListening();
      expect(controller.current.phase, RecorderPhase.paused);

      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(factoryCalls, 1);
      await controller.dispose();
    });
  });

  test('音频源启动失败暂停：看门狗按退避自动重试', () async {
    await withClock(Clock.fixed(DateTime(2026, 10, 12, 9)), () async {
      Future<RecordingEngine> throwingSourceFactory() async {
        factoryCalls++;
        final source = ThrowingStartSource();
        return RecordingEngine(
          recorder: AutoRecorder(
            source: source,
            vad: ThresholdVad(),
            writer: MemoryWriter(),
            recordings: MemoryRecordings(),
            diskSpace: disk,
            dataDir: '/data',
          ),
          source: source,
          vad: ThresholdVad(),
        );
      }

      final controller = DesktopRecorderController(
        engineFactory: throwingSourceFactory,
        stallThreshold: const Duration(milliseconds: 200),
        stallBackoffCap: const Duration(milliseconds: 600),
        stallTickInterval: const Duration(milliseconds: 20),
      );
      await controller.startListening();
      expect(controller.current.phase, RecorderPhase.paused);
      expect(controller.current.pauseReason, contains(kAudioStartFailedPausePrefix));

      // 首次重试在阈值后；第二次须再等翻倍的退避（400ms），450ms 内只重试一次。
      await Future<void>.delayed(const Duration(milliseconds: 450));
      expect(factoryCalls, 2);
      await controller.dispose();
    });
  });

  test('帧恢复后退避归零：再次断流仍按基础阈值重建', () async {
    await withClock(Clock.fixed(DateTime(2026, 10, 12, 9)), () async {
      final sources = <PumpFrameSource>[];
      Future<RecordingEngine> factory() async {
        factoryCalls++;
        final source = PumpFrameSource();
        sources.add(source);
        return RecordingEngine(
          recorder: AutoRecorder(
            source: source,
            vad: ThresholdVad(),
            writer: MemoryWriter(),
            recordings: MemoryRecordings(),
            diskSpace: disk,
            dataDir: '/data',
          ),
          source: source,
          vad: ThresholdVad(),
        );
      }

      final controller = DesktopRecorderController(
        engineFactory: factory,
        stallThreshold: const Duration(milliseconds: 200),
        stallBackoffCap: const Duration(milliseconds: 600),
        stallTickInterval: const Duration(milliseconds: 20),
      );
      await controller.startListening();
      sources.last.pump(20);
      await flushFrames();

      // 第一次断流 → 重建（进入退避）。
      await Future<void>.delayed(const Duration(milliseconds: 350));
      expect(factoryCalls, 2);

      // 新引擎恢复供帧 → 退避归零；再次断流应在基础阈值（200ms）后重建，
      // 而非翻倍的 400ms。
      sources.last.pump(20, amplitude: 0.1);
      await flushFrames();
      await Future<void>.delayed(const Duration(milliseconds: 350));
      expect(factoryCalls, 3);
      await controller.dispose();
    });
  });

  // ---------------------------------------------------------------------------
  // #9 输入流异常结束后的自愈
  // ---------------------------------------------------------------------------

  test('输入流异常结束（onDone）→ paused，看门狗按退避重建并恢复监听', () async {
    final sources = <PumpFrameSource>[];
    Future<RecordingEngine> factory() async {
      factoryCalls++;
      final source = PumpFrameSource();
      sources.add(source);
      return RecordingEngine(
        recorder: AutoRecorder(
          source: source,
          vad: ThresholdVad(),
          writer: MemoryWriter(),
          recordings: MemoryRecordings(),
          diskSpace: disk,
          dataDir: '/data',
        ),
        source: source,
        vad: ThresholdVad(),
      );
    }

    final controller = DesktopRecorderController(
      engineFactory: factory,
      stallThreshold: const Duration(milliseconds: 100),
      stallBackoffCap: const Duration(milliseconds: 300),
      stallTickInterval: const Duration(milliseconds: 20),
      interruptRetryDelays: const [
        Duration(milliseconds: 50),
        Duration(milliseconds: 100),
        Duration(milliseconds: 200),
      ],
    );
    await controller.startListening();
    expect(controller.current.phase, RecorderPhase.listening);

    sources.last.end();
    await waitUntil(() => controller.current.phase == RecorderPhase.paused, label: '源结束后进入 paused');
    expect(controller.current.pauseReason, startsWith(kAudioInterruptedPausePrefix));
    final callsAtStop = factoryCalls;
    expect(callsAtStop, 1);

    await waitUntil(
      () => factoryCalls > callsAtStop && controller.current.phase == RecorderPhase.listening,
      label: '看门狗重建引擎并回到监听',
    );
    expect(controller.current.phase, RecorderPhase.listening);
    await controller.dispose();
  });

  test('输入流出错（onError）同样自愈；用户主动 stop 后不再重建', () async {
    final sources = <PumpFrameSource>[];
    Future<RecordingEngine> factory() async {
      factoryCalls++;
      final source = PumpFrameSource();
      sources.add(source);
      return RecordingEngine(
        recorder: AutoRecorder(
          source: source,
          vad: ThresholdVad(),
          writer: MemoryWriter(),
          recordings: MemoryRecordings(),
          diskSpace: disk,
          dataDir: '/data',
        ),
        source: source,
        vad: ThresholdVad(),
      );
    }

    final controller = DesktopRecorderController(
      engineFactory: factory,
      stallThreshold: const Duration(milliseconds: 100),
      stallBackoffCap: const Duration(milliseconds: 300),
      stallTickInterval: const Duration(milliseconds: 20),
      interruptRetryDelays: const [Duration(milliseconds: 50)],
    );
    await controller.startListening();
    sources.last.fail(StateError('系统结束麦克风流'));
    await waitUntil(
      () => controller.current.phase == RecorderPhase.paused,
      label: 'onError 后进入 paused',
    );
    expect(controller.current.pauseReason, startsWith(kAudioInterruptedPausePrefix));
    await waitUntil(
      () => factoryCalls > 1 && controller.current.phase == RecorderPhase.listening,
      label: 'onError 后自愈',
    );

    // 用户主动停止后，即使再模拟一次异常结束也不能复活。
    await controller.stopListening();
    final callsAfterStop = factoryCalls;
    await Future<void>.delayed(const Duration(milliseconds: 250));
    expect(controller.current.phase, RecorderPhase.stopped);
    expect(factoryCalls, callsAfterStop, reason: '主动停止后看门狗不应重建');
    await controller.dispose();
  });

  // ---------------------------------------------------------------------------
  // #12 启动中停止：在途 start 作废
  // ---------------------------------------------------------------------------

  test('start 未完成时 stop：源不再采集，控制器与引擎都停在 stopped', () async {
    final source = DelayedStartSource(const Duration(milliseconds: 80));
    late RecordingEngine engine;

    Future<RecordingEngine> factory() async {
      factoryCalls++;
      engine = RecordingEngine(
        recorder: AutoRecorder(
          source: source,
          vad: ThresholdVad(),
          writer: MemoryWriter(),
          recordings: MemoryRecordings(),
          diskSpace: disk,
          dataDir: '/data',
        ),
        source: source,
        vad: ThresholdVad(),
      );
      return engine;
    }

    final controller = DesktopRecorderController(engineFactory: factory);
    final startFuture = controller.startListening();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    await controller.stopListening();
    await startFuture;
    await Future<void>.delayed(const Duration(milliseconds: 120));

    expect(controller.current.phase, RecorderPhase.stopped);
    expect(controller.hasEngine, isFalse);
    expect(engine.recorder.current.phase, RecorderPhase.stopped);
    expect(engine.recorder.stopReason, RecorderStopReason.user);
    expect(source.isCollecting, isFalse, reason: '停止后不能继续订阅音频流');
    expect(source.startCalls, 1, reason: '重复 start 应幂等，不重复开麦克风');
    expect(source.stopCalls, greaterThanOrEqualTo(1));

    await controller.dispose();
  });
}
