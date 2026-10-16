/// DesktopRecorderController 测试：假引擎驱动启停、暂停重试重建、设置重建。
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

  RecordingEngine engineFactory() {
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
      RecordingEngine throwingFactory() {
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
      RecordingEngine throwingFactory() {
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
      RecordingEngine liveEngineFactory() {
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
}
