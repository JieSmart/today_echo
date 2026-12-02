/// MicFrameSource 的单元测试：用 mocktail 替身驱动 record，
/// 校验启动配置（16k/mono/pcm16/voiceRecognition/关闭 AGC 等）、
/// 字节流到 float 流的转换（含奇数字节跨事件）、start/stop 生命周期。
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:echo_audio/echo_audio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:record/record.dart';

class MockAudioRecorder extends Mock implements AudioRecorder {}

void main() {
  late MockAudioRecorder recorder;
  // startStream 每次调用发一个新的单订阅 controller（单订阅流 cancel 后不可再听）。
  final List<StreamController<Uint8List>> issued = <StreamController<Uint8List>>[];
  StreamController<Uint8List> raw() => issued.last;

  setUpAll(() {
    registerFallbackValue(MicFrameSource.buildConfig());
  });

  setUp(() {
    recorder = MockAudioRecorder();
    issued.clear();
    when(() => recorder.startStream(any())).thenAnswer((_) async {
      final StreamController<Uint8List> controller = StreamController<Uint8List>();
      issued.add(controller);
      return controller.stream;
    });
    when(() => recorder.stop()).thenAnswer((_) async => null);
    when(() => recorder.hasPermission(request: any(named: 'request')))
        .thenAnswer((_) async => true);
  });

  tearDown(() {
    // 不能 await：从未被监听的 StreamController 其 close() future 永不完成。
    for (final StreamController<Uint8List> controller in issued) {
      unawaited(controller.close());
    }
  });

  group('buildConfig', () {
    test('16 kHz / 单声道 / PCM16，关闭 AGC、回声消除与降噪', () {
      final RecordConfig config = MicFrameSource.buildConfig();
      expect(config.sampleRate, 16000);
      expect(config.numChannels, 1);
      expect(config.encoder, AudioEncoder.pcm16bits);
      expect(config.autoGain, isFalse);
      expect(config.echoCancel, isFalse);
      expect(config.noiseSuppress, isFalse);
    });

    test('Android 音源为 voiceRecognition', () {
      final RecordConfig config = MicFrameSource.buildConfig();
      expect(config.androidConfig.audioSource, AndroidAudioSource.voiceRecognition);
    });

    test('device 透传给 RecordConfig；不传时为系统默认（null）', () {
      const device = InputDevice(id: 'usb-1', label: 'USB Mic');
      final selected = MicFrameSource.buildConfig(device: device);
      expect(selected.device, device);
      expect(MicFrameSource.buildConfig().device, isNull);
    });
  });

  group('MicFrameSource', () {
    test('start 把上述配置传给 recorder.startStream', () async {
      final MicFrameSource source = MicFrameSource(recorder: recorder);
      await source.start();

      final List<dynamic> captured = verify(() => recorder.startStream(captureAny())).captured;
      expect(captured, hasLength(1));
      final RecordConfig config = captured.single as RecordConfig;
      expect(config.sampleRate, 16000);
      expect(config.numChannels, 1);
      expect(config.encoder, AudioEncoder.pcm16bits);
      expect(config.autoGain, isFalse);
      expect(config.echoCancel, isFalse);
      expect(config.noiseSuppress, isFalse);
      expect(config.androidConfig.audioSource, AndroidAudioSource.voiceRecognition);
      await source.stop();
    });

    test('选定设备失效时回退系统默认并重试一次', () async {
      var calls = 0;
      final fallbackStream = StreamController<Uint8List>();
      when(() => recorder.startStream(any())).thenAnswer((_) async {
        calls++;
        if (calls == 1) throw StateError('device not found');
        issued.add(fallbackStream);
        return fallbackStream.stream;
      });
      const device = InputDevice(id: 'gone', label: '已拔掉的麦克风');
      final source = MicFrameSource(recorder: recorder, device: device);

      await source.start();

      final captured = verify(() => recorder.startStream(captureAny())).captured;
      expect(captured, hasLength(2), reason: '失败后应再试一次默认设备');
      expect((captured[0] as RecordConfig).device, device);
      expect((captured[1] as RecordConfig).device, isNull);
      await source.stop();
    });

    test('listInputDevices 包装 recorder 的枚举结果', () async {
      const devices = [InputDevice(id: 'a', label: 'Mic A'), InputDevice(id: 'b', label: 'Mic B')];
      when(() => recorder.listInputDevices()).thenAnswer((_) async => devices);
      final source = MicFrameSource(recorder: recorder);

      expect(await source.listInputDevices(), devices);
    });

    test('sampleRate 契约为 16000', () {
      final MicFrameSource source = MicFrameSource(recorder: recorder);
      expect(source.sampleRate, 16000);
    });

    test('字节流转 float：偶数字节事件', () async {
      final MicFrameSource source = MicFrameSource(recorder: recorder);
      final Stream<Float32List> stream = await source.start();
      final List<Float32List> events = <Float32List>[];
      final Completer<void> done = Completer<void>();
      stream.listen(events.add, onDone: done.complete);

      raw().add(Uint8List.fromList(<int>[0x00, 0x00, 0xFF, 0x7F]));
      await raw().close();
      await done.future;

      expect(events, hasLength(1));
      expect(events.single.length, 2);
      expect(events.single[0], 0.0);
      expect(events.single[1], closeTo(32767 / 32768, 1e-12));
    });

    test('奇数字节事件跨事件拼接不丢样本', () async {
      final MicFrameSource source = MicFrameSource(recorder: recorder);
      final Stream<Float32List> stream = await source.start();
      final List<double> collected = <double>[];
      final Completer<void> done = Completer<void>();
      stream.listen((Float32List e) => collected.addAll(e), onDone: done.complete);

      // 3 字节：1 个完整采样 + 残余 0x02；下一事件首字节 0x03 与之拼接。
      raw().add(Uint8List.fromList(<int>[0x01, 0x00, 0x02]));
      raw().add(Uint8List.fromList(<int>[0x03, 0x00, 0x04]));
      await raw().close();
      await done.future;

      expect(collected, hasLength(3));
      expect(collected[0], closeTo(1 / 32768, 1e-12));
      expect(collected[1], closeTo(0x0302 / 32768, 1e-12));
      expect(collected[2], closeTo(0x0400 / 32768, 1e-12));
    });

    test('stop 停止采集并结束采样流', () async {
      final MicFrameSource source = MicFrameSource(recorder: recorder);
      final Stream<Float32List> stream = await source.start();
      final Completer<void> done = Completer<void>();
      stream.listen(null, onDone: done.complete);

      await source.stop();
      await done.future;
      verify(() => recorder.stop()).called(1);
    });

    test('重复 start 须先 stop，否则抛 StateError', () async {
      final MicFrameSource source = MicFrameSource(recorder: recorder);
      await source.start();
      await expectLater(source.start(), throwsStateError);
      await source.stop();
      // stop 之后可以重新 start。
      final Stream<Float32List> stream = await source.start();
      expect(stream, isNotNull);
      await source.stop();
    });

    test('原始流自行结束（设备被系统抢走）：采样流关闭且可重新 start', () async {
      final MicFrameSource source = MicFrameSource(recorder: recorder);
      final Stream<Float32List> stream = await source.start();
      final Completer<void> done = Completer<void>();
      stream.listen(null, onDone: done.complete);

      // 插件自行结束 raw 流（不经过 stop()）。
      await raw().close();
      await done.future;

      // _running 已复位：无需 stop 即可直接重新 start。
      final Stream<Float32List> second = await source.start();
      expect(second, isNotNull);
      await source.stop();
    });

    test('空字节事件不产生空采样事件', () async {
      final MicFrameSource source = MicFrameSource(recorder: recorder);
      final Stream<Float32List> stream = await source.start();
      final List<Float32List> events = <Float32List>[];
      final Completer<void> done = Completer<void>();
      stream.listen(events.add, onDone: done.complete);

      raw().add(Uint8List(0));
      raw().add(Uint8List.fromList(<int>[0x00, 0x00]));
      await raw().close();
      await done.future;

      // 只有 1 个事件（来自 2 字节事件），空事件被过滤。
      expect(events, hasLength(1));
      expect(events.single.length, 1);
    });

    test('recorder.stop 抛错时向外传播', () async {
      final MicFrameSource source = MicFrameSource(recorder: recorder);
      await source.start();
      when(() => recorder.stop()).thenThrow(StateError('already stopped'));
      await expectLater(source.stop(), throwsStateError);
    });

    test('recorder.stop 抛错后 running 复位，随后可再次 start', () async {
      final MicFrameSource source = MicFrameSource(recorder: recorder);
      await source.start();
      var stopCalls = 0;
      when(() => recorder.stop()).thenAnswer((_) async {
        stopCalls++;
        if (stopCalls == 1) {
          throw StateError('already stopped');
        }
        return null;
      });

      await expectLater(source.stop(), throwsStateError);
      // 第一次 stop 失败也必须复位 _running / controller，否则再次 start 会撞锁。
      final Stream<Float32List> again = await source.start();
      expect(again, isNotNull);
      await source.stop();
      verify(() => recorder.stop()).called(2);
    });

    test('重复 stop 幂等：不抛错、不重复调用 recorder.stop', () async {
      final MicFrameSource source = MicFrameSource(recorder: recorder);
      await source.start();
      await source.stop();
      await source.stop();
      await source.stop();
      verify(() => recorder.stop()).called(1);
    });

    test('stop 失败后再次 stop 仍是幂等空操作，不重复抛错', () async {
      final MicFrameSource source = MicFrameSource(recorder: recorder);
      await source.start();
      var stopCalls = 0;
      when(() => recorder.stop()).thenAnswer((_) async {
        stopCalls++;
        throw StateError('stop failed');
      });
      await expectLater(source.stop(), throwsStateError);
      await source.stop(); // 已复位：直接返回，不再调用底层 stop。
      expect(stopCalls, 1);
    });

    test('start 失败后状态回滚，可再次 start', () async {
      var calls = 0;
      when(() => recorder.startStream(any())).thenAnswer((_) async {
        calls++;
        if (calls == 1) {
          throw StateError('microphone busy');
        }
        final controller = StreamController<Uint8List>();
        issued.add(controller);
        return controller.stream;
      });
      final MicFrameSource source = MicFrameSource(recorder: recorder);
      await expectLater(source.start(), throwsStateError);
      final Stream<Float32List> stream = await source.start();
      expect(stream, isNotNull);
      await source.stop();
    });

    test('hasPermission 透传给 recorder', () async {
      final MicFrameSource source = MicFrameSource(recorder: recorder);
      expect(await source.hasPermission(request: false), isTrue);
      verify(() => recorder.hasPermission(request: false)).called(1);
    });

    test('麦克风错误透传到采样流', () async {
      final MicFrameSource source = MicFrameSource(recorder: recorder);
      final Stream<Float32List> stream = await source.start();
      final Object error = StateError('boom');
      final Completer<void> errored = Completer<void>();
      late final Object? received;
      stream.listen(
        null,
        onError: (Object e) {
          received = e;
          errored.complete();
        },
      );
      raw().addError(error);
      await errored.future;
      expect(received, same(error));
      await source.stop();
    });
  });
}
