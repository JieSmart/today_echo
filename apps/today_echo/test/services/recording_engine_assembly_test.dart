/// 录音引擎装配：真实 WavSegmentWriter 落盘 raw/，以及 inputDevice /
/// 静音超时 / 磁盘阈值 / VAD 注入确实进入 AutoRecorder。
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:echo_core/echo_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record/record.dart' show InputDevice;

import 'package:today_echo/services/recording_engine.dart';

final class _FakeSource implements AudioFrameSource {
  final controller = StreamController<Float32List>();
  int starts = 0;
  int stops = 0;

  @override
  int get sampleRate => 16000;

  @override
  Future<Stream<Float32List>> start() async {
    starts++;
    return controller.stream;
  }

  @override
  Future<void> stop() async {
    stops++;
    if (!controller.isClosed) await controller.close();
  }
}

final class _AlwaysSpeechVad implements VoiceDetector {
  int disposes = 0;

  @override
  int get frameSize => 512;

  @override
  bool isSpeech(Float32List frame) => true;

  @override
  void reset() {}

  @override
  void dispose() => disposes++;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;
  setUp(() async {
    temp = await Directory.systemTemp.createTemp('echo_engine_assembly');
  });
  tearDown(() async {
    if (await temp.exists()) await temp.delete(recursive: true);
  });

  test('fake source 触发录音：raw/ 真落盘 WAV，静音与磁盘参数进 AutoRecorder', () async {
    final source = _FakeSource();
    final vad = _AlwaysSpeechVad();
    final engine = buildRecordingEngine(
      dataRoot: temp.path,
      vadModelPath: '${temp.path}/models/silero_vad.onnx',
      minFreeBytes: 42 * 1024 * 1024,
      silenceTimeoutMinutes: 9,
      recordings: const NoopRecordingRepository(),
      diskSpace: const UnavailableDiskSpace(),
      sourceOverride: source,
      vadOverride: vad,
    );

    expect(engine.vad, same(vad));
    expect(engine.recorder.config.silenceTimeout, const Duration(minutes: 9));
    expect(engine.recorder.minFreeBytes, 42 * 1024 * 1024);

    await engine.recorder.startListening();
    expect(source.starts, 1);
    expect(engine.recorder.current.phase, RecorderPhase.listening);

    // 16000 样本 = 1s 连续人声（触发防抖 500ms），足以开一段并写盘。
    source.controller.add(Float32List.fromList(List<double>.filled(16000, 0.2)));
    await Future<void>.delayed(const Duration(milliseconds: 300));

    await engine.recorder.finishSegment();
    await engine.recorder.stopListening();

    final raw = Directory('${temp.path}/raw');
    expect(await raw.exists(), isTrue, reason: 'WavSegmentWriter 必须建 raw/');
    final wavs = await raw
        .list(recursive: true)
        .where((entity) => entity is File && entity.path.endsWith('.wav'))
        .cast<File>()
        .toList();
    expect(wavs, hasLength(1), reason: '一段人声应落一个 WAV');
    final bytes = await wavs.single.readAsBytes();
    expect(bytes.length, greaterThan(44), reason: '文件头之外必须真有 PCM 数据');
    // 标准 WAV 魔数。
    expect(String.fromCharCodes(bytes.take(4)), 'RIFF');
    expect(String.fromCharCodes(bytes.skip(8).take(4)), 'WAVE');
    // VAD 生命周期归引擎持有者（Desktop / Android controller），录音器停止
    // 只收尾片段；这里显式释放验证是同一个实例。
    engine.vad.dispose();
    expect(vad.disposes, 1);
    engine.live?.dispose();
    expect(source.stops, 1);
  });

  test('inputDevice 原样交给音源工厂；空 id 时为主默认（null）', () async {
    InputDevice? captured;
    final source = _FakeSource();
    final engine = buildRecordingEngine(
      dataRoot: temp.path,
      vadModelPath: '${temp.path}/vad.onnx',
      minFreeBytes: 1,
      silenceTimeoutMinutes: 3,
      recordings: const NoopRecordingRepository(),
      diskSpace: const UnavailableDiskSpace(),
      inputDevice: const InputDevice(id: 'mic-42', label: '桌面麦克风'),
      sourceFactory: (device) {
        captured = device;
        return source;
      },
      vadOverride: _AlwaysSpeechVad(),
    );

    expect(captured!.id, 'mic-42');
    expect(captured!.label, '桌面麦克风');
    expect(engine.source, same(source));

    InputDevice? defaultDevice = const InputDevice(id: 'sentinel', label: 'sentinel');
    buildRecordingEngine(
      dataRoot: temp.path,
      vadModelPath: '${temp.path}/vad.onnx',
      minFreeBytes: 1,
      silenceTimeoutMinutes: 3,
      recordings: const NoopRecordingRepository(),
      diskSpace: const UnavailableDiskSpace(),
      sourceFactory: (device) {
        defaultDevice = device;
        return source;
      },
      vadOverride: _AlwaysSpeechVad(),
    );
    expect(defaultDevice, isNull, reason: 'settings.inputDeviceId 为空 = 系统默认');
  });
}
