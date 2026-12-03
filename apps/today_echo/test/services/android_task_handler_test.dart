/// Android 服务 isolate 生命周期：命令 → 配置 → 引擎装配 → 流转发 → 收尾。
///
/// 不启动真实前台服务：handler 的 engineBuilder / sendToMain / updateService
/// 全部注入，builder 用 fake source/VAD/writer 构造真的 AutoRecorder，因此
/// 断言的是「配置真的进了引擎」而不是只比对 map。
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:echo_core/echo_core.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/services/android/android_task_handler.dart';
import 'package:today_echo/services/recording_engine.dart';

final class _FakeSource implements AudioFrameSource {
  final _controller = StreamController<Float32List>();
  int starts = 0;
  int stops = 0;

  @override
  int get sampleRate => 16000;

  @override
  Future<Stream<Float32List>> start() async {
    starts++;
    return _controller.stream;
  }

  @override
  Future<void> stop() async {
    stops++;
    if (!_controller.isClosed) await _controller.close();
  }

  /// 模拟麦克风被系统掐断（输入流错误）。
  void fail(Object error) {
    if (!_controller.isClosed) {
      _controller.addError(error);
    }
  }
}

final class _FakeVad implements VoiceDetector {
  int disposes = 0;

  @override
  int get frameSize => 512;

  @override
  bool isSpeech(Float32List frame) => false;

  @override
  void reset() {}

  @override
  void dispose() => disposes++;
}

final class _FakeWriter implements SegmentWriter {
  @override
  Future<String> open(String recordingId) async => '/tmp/$recordingId.wav';

  @override
  Future<void> write(Float32List samples) async {}

  @override
  Future<void> closeAndTruncate(int keepSamples) async {}
}

/// 一次测试装配出的引擎与它的 fake 部件。
final class _BuiltEngine {
  _BuiltEngine(this.source, this.vad, this.engine);

  final _FakeSource source;
  final _FakeVad vad;
  final RecordingEngine engine;
}

Map<String, Object?> _command({
  String cmd = 'startListening',
  String inputDeviceId = '',
  String inputDeviceLabel = '',
  List<String> glossary = const ['Flutter'],
  int silenceTimeoutMinutes = 5,
  int minFreeBytes = 123456,
  String tier = 'medium',
}) => <String, Object?>{
  'cmd': cmd,
  'dataRoot': '/tmp/echo-data',
  'vadModelPath': '/tmp/echo-data/models/silero_vad.onnx',
  'liveAsrModelRoot': '/tmp/echo-data/models',
  'liveAsrSource': 'remote',
  'asrBaseUrl': 'wss://asr.example.com',
  'liveAsrOptionId': 'paraformer',
  'liveAsrTier': tier,
  'liveAsrGlossary': glossary,
  'inputDeviceId': inputDeviceId,
  'inputDeviceLabel': inputDeviceLabel,
  'silenceTimeoutMinutes': silenceTimeoutMinutes,
  'minFreeBytes': minFreeBytes,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('start → reinit → stop → engineError → onDestroy 全链路', () async {
    final sent = <Map<String, Object?>>[];
    final notes = <String>[];
    final configs = <EchoRecorderTaskConfig>[];
    final built = <_BuiltEngine>[];
    void Function(Object, StackTrace)? engineOnError;

    Future<void> drain() => Future<void>.delayed(Duration.zero);

    final handler = EchoRecorderTaskHandler(
      sendToMain: sent.add,
      updateService: notes.add,
      engineBuilder: (config, onError) {
        configs.add(config);
        engineOnError = onError;
        final source = _FakeSource();
        final vad = _FakeVad();
        final engine = RecordingEngine(
          recorder: AutoRecorder(
            source: source,
            vad: vad,
            writer: _FakeWriter(),
            recordings: const NoopRecordingRepository(),
            diskSpace: const UnavailableDiskSpace(),
            dataDir: '/tmp/echo-data',
            config: const RecorderConfig().copyWith(
              silenceTimeout: Duration(minutes: config.silenceTimeoutMinutes),
            ),
            minFreeBytes: config.minFreeBytes,
            onError: onError,
          ),
          source: source,
          vad: vad,
        );
        built.add(_BuiltEngine(source, vad, engine));
        return engine;
      },
    );

    await handler.onStart(DateTime(2026, 12, 1), TaskStarter.developer);
    expect(sent.single, {'evt': 'ready'});

    handler.onReceiveData(
      _command(inputDeviceId: 'mic-1', inputDeviceLabel: '桌上麦克风', silenceTimeoutMinutes: 7),
    );
    await drain();

    expect(configs, hasLength(1));
    expect(configs.single.dataRoot, '/tmp/echo-data');
    expect(configs.single.vadModelPath, endsWith('silero_vad.onnx'));
    expect(configs.single.liveAsrSource, 'remote');
    expect(configs.single.asrBaseUrl, 'wss://asr.example.com');
    expect(configs.single.liveAsrOptionId, 'paraformer');
    expect(configs.single.liveAsrTier, 'medium');
    expect(configs.single.liveAsrGlossary, ['Flutter']);
    expect(configs.single.inputDeviceId, 'mic-1');
    expect(configs.single.inputDeviceLabel, '桌上麦克风');
    expect(configs.single.silenceTimeoutMinutes, 7);
    expect(configs.single.minFreeBytes, 123456);
    // 配置确实进了 AutoRecorder，不只是解析层。
    expect(built.single.engine.recorder.config.silenceTimeout, const Duration(minutes: 7));
    expect(built.single.engine.recorder.minFreeBytes, 123456);
    expect(built.single.engine.recorder.current.phase, RecorderPhase.listening);
    expect(handler.debugActiveSubscriptions, 3, reason: 'status/level/live 三条流都应订阅');
    expect(built.single.source.starts, 1);
    expect(notes, contains('正在聆听，等待人声'));
    expect(sent.where((e) => e['phase'] == 'listening'), isNotEmpty);

    // 改麦克风 / 术语表 / 静音超时后 reinit：旧引擎收尾，新引擎拿到新值。
    handler.onReceiveData(
      _command(
        cmd: 'reinit',
        inputDeviceId: 'mic-2',
        inputDeviceLabel: '耳机麦克风',
        glossary: const ['今日回响'],
        silenceTimeoutMinutes: 12,
        minFreeBytes: 999,
      ),
    );
    await drain();

    expect(configs, hasLength(2));
    expect(built, hasLength(2));
    expect(built.first.source.stops, 1, reason: 'reinit 必须先收尾旧音频源');
    expect(built.first.vad.disposes, 1, reason: 'reinit 必须释放旧 VAD');
    expect(configs.last.inputDeviceId, 'mic-2');
    expect(configs.last.liveAsrGlossary, ['今日回响']);
    expect(built.last.engine.recorder.config.silenceTimeout, const Duration(minutes: 12));
    expect(built.last.engine.recorder.minFreeBytes, 999);

    // 引擎内部错误原样转成主 isolate 的 engineError 事件。
    engineOnError!(StateError('麦克风被拔掉'), StackTrace.current);
    await drain();
    expect(
      sent.any((e) => e['evt'] == 'engineError' && '${e['message']}'.contains('麦克风被拔掉')),
      isTrue,
    );

    handler.onReceiveData(const {'cmd': 'finishSegment'});
    await drain();

    handler.onReceiveData(const {'cmd': 'stopListening'});
    await drain();
    expect(built.last.source.stops, 1);
    expect(built.last.vad.disposes, 1);
    expect(built.last.engine.recorder.current.phase, RecorderPhase.stopped);
    expect(handler.debugActiveSubscriptions, 0, reason: 'stop 必须取消三条流订阅');

    // 用户主动停止后 onDestroy 不再误报「被系统终止」。
    sent.clear();
    await handler.onDestroy(DateTime(2026, 12, 1), false);
    expect(sent.where((e) => e['evt'] != 'log'), isEmpty);

    // 监听中被系统终止：先 teardown，再回一条 paused 说明原因。
    handler.onReceiveData(_command());
    await drain();
    expect(handler.debugHasEngine, isTrue);
    sent.clear();
    await handler.onDestroy(DateTime(2026, 12, 1), true);
    expect(handler.debugHasEngine, isFalse);
    final events = sent.where((e) => e['evt'] != 'log').toList();
    expect(events, hasLength(1));
    expect(events.single['phase'], 'paused');
    expect(events.single['pauseReason'], '前台服务被系统终止');
  });

  test('音频中断 paused：退避重建；用户 stop 取消所有重试', () async {
    final sent = <Map<String, Object?>>[];
    final built = <_BuiltEngine>[];

    Future<void> drain() => Future<void>.delayed(Duration.zero);
    Future<void> waitUntil(bool Function() condition, {String? label}) async {
      final sw = Stopwatch()..start();
      while (!condition()) {
        if (sw.elapsed > const Duration(seconds: 3)) {
          fail('等待条件超时${label == null ? '' : '：$label'}');
        }
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
    }

    final handler = EchoRecorderTaskHandler(
      sendToMain: sent.add,
      updateService: (_) {},
      retryDelays: const [Duration(milliseconds: 10), Duration(milliseconds: 20)],
      engineBuilder: (config, onError) {
        final source = _FakeSource();
        final vad = _FakeVad();
        final engine = RecordingEngine(
          recorder: AutoRecorder(
            source: source,
            vad: vad,
            writer: _FakeWriter(),
            recordings: const NoopRecordingRepository(),
            diskSpace: const UnavailableDiskSpace(),
            dataDir: '/tmp/echo-data',
            minFreeBytes: config.minFreeBytes,
            onError: onError,
          ),
          source: source,
          vad: vad,
        );
        built.add(_BuiltEngine(source, vad, engine));
        return engine;
      },
    );

    handler.onReceiveData(_command());
    await drain();
    expect(built, hasLength(1));
    expect(built.single.engine.recorder.current.phase, RecorderPhase.listening);

    // 麦克风被掐断：AutoRecorder 发 paused（不是 stopped），服务侧按退避重建。
    built.single.source.fail(StateError('麦克风被系统掐断'));
    await waitUntil(
      () => sent.any(
        (e) =>
            e['phase'] == 'paused' &&
            '${e['pauseReason']}'.startsWith(kAudioInterruptedPausePrefix),
      ),
      label: '服务侧收到中断 paused',
    );
    await waitUntil(
      () =>
          built.length == 2 && built.last.engine.recorder.current.phase == RecorderPhase.listening,
      label: '退避后重建并回到 listening',
    );
    // 成功回到 listening 后定时器应已取消，不会再多建引擎。
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(built, hasLength(2));

    // 再次中断后用户马上 stop：在途重试必须全部取消。
    built.last.source.fail(StateError('再次被掐断'));
    await waitUntil(
      () => sent.where((e) => e['phase'] == 'paused').length >= 2,
      label: '第二次中断 paused 已到达',
    );
    handler.onReceiveData(const {'cmd': 'stopListening'});
    await drain();
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(built, hasLength(2), reason: '用户 stop 后不能再重建');
    expect(handler.debugHasEngine, isFalse);
    expect(handler.debugActiveSubscriptions, 0);
  });

  test('装配抛错：回 engineError + paused，不留下半成品引擎', () async {
    final sent = <Map<String, Object?>>[];
    final handler = EchoRecorderTaskHandler(
      sendToMain: sent.add,
      updateService: (_) {},
      engineBuilder: (_, _) => throw StateError('VAD 模型损坏'),
    );

    handler.onReceiveData(_command());
    await Future<void>.delayed(Duration.zero);

    expect(sent.where((e) => e['evt'] == 'engineError'), hasLength(1));
    final paused = sent.where((e) => e['phase'] == 'paused').toList();
    expect(paused, hasLength(1));
    expect('${paused.single['pauseReason']}', contains('VAD 模型损坏'));
    expect(handler.debugHasEngine, isFalse);
  });
}
