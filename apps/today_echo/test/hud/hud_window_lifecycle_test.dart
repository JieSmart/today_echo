/// HUD 主窗侧生命周期：一次创建 + show/hide 复用、ready 补快照、
/// finishSegment/restoreMain 命令落点、dispose 取消订阅；以及协议编解码。
library;

import 'dart:async';

import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:echo_core/echo_core.dart';
import 'package:flutter/services.dart' show MethodCall;
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:today_echo/ui/hud/hud_window_keeper.dart';
import 'package:today_echo/ui/hud/hud_window_protocol.dart';

class _MockWindowController extends Mock implements WindowController {}

final class _FakeRecorder implements RecorderController {
  @override
  RecorderStatus current = const RecorderStatus(phase: RecorderPhase.stopped);
  final statusController = StreamController<RecorderStatus>.broadcast();
  final levelController = StreamController<double>.broadcast();
  final transcriptController = StreamController<List<LiveUtterance>>.broadcast();
  int finishCalls = 0;
  int startCalls = 0;
  int stopCalls = 0;

  void emit(RecorderStatus status) {
    current = status;
    statusController.add(status);
  }

  void emitLevel(double level) => levelController.add(level);

  void emitTranscript(List<LiveUtterance> lines) => transcriptController.add(lines);

  @override
  Stream<RecorderStatus> get status => statusController.stream;

  @override
  Stream<double> get levels => levelController.stream;

  @override
  Stream<List<LiveUtterance>> get liveTranscript => transcriptController.stream;

  @override
  Future<void> finishSegment() async => finishCalls++;

  @override
  Future<void> startListening() async => startCalls++;

  @override
  Future<void> stopListening() async => stopCalls++;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HudWindowKeeper', () {
    late _MockWindowController main;
    late _MockWindowController hud;
    late _FakeRecorder recorder;
    late StreamController<AppSettings> settings;
    late List<WindowConfiguration> created;
    late List<(String, Object?)> calls;
    Future<dynamic> Function(MethodCall)? mainHandler;
    late int createCount;
    late int restoreCalls;

    setUp(() {
      main = _MockWindowController();
      hud = _MockWindowController();
      recorder = _FakeRecorder();
      settings = StreamController<AppSettings>.broadcast();
      created = [];
      calls = [];
      createCount = 0;
      restoreCalls = 0;

      when(
        () => main.setWindowMethodHandler(any<Future<dynamic> Function(MethodCall)?>()),
      ).thenAnswer((invocation) async {
        mainHandler = invocation.positionalArguments.first as Future<dynamic> Function(MethodCall)?;
      });
      when(() => hud.show()).thenAnswer((_) async {});
      when(() => hud.hide()).thenAnswer((_) async {});
      when(() => hud.invokeMethod<dynamic>(any<String>(), any<dynamic>()))
          .thenAnswer((invocation) async {
            calls.add((
              invocation.positionalArguments[0] as String,
              invocation.positionalArguments.length > 1 ? invocation.positionalArguments[1] : null,
            ));
            return null;
          });
    });

    tearDown(() async {
      await settings.close();
      await recorder.statusController.close();
      await recorder.levelController.close();
      await recorder.transcriptController.close();
    });

    Future<void> drain() => Future<void>.delayed(const Duration(milliseconds: 10));

    Future<HudWindowKeeper> build({RecorderStatus? initial}) async {
      if (initial != null) recorder.current = initial;
      final keeper = HudWindowKeeper(
        recorder: recorder,
        onRestoreMain: () async => restoreCalls++,
        settingsStream: settings.stream,
        initialSettings: const AppSettings(themeVariant: AppThemeVariant.moon),
        isMacOS: true,
        mainWindowProvider: () async => main,
        createHudWindow: (configuration) async {
          createCount++;
          created.add(configuration);
          return hud;
        },
      );
      await keeper.init();
      return keeper;
    }

    test('首次 listening 只 create 一次；hide 不销毁；再次 listening 复用', () async {
      final keeper = await build();
      expect(mainHandler, isNotNull);
      expect(createCount, 0, reason: 'stopped 基线不应创建窗口');

      recorder.emit(const RecorderStatus(phase: RecorderPhase.listening));
      await drain();

      expect(createCount, 1);
      expect(created.single.arguments, 'hud:${AppThemeVariant.moon.name}');
      expect(created.single.hiddenAtLaunch, isTrue);
      expect(calls.any((c) => c.$1 == HudWindowMethod.status), isTrue);

      recorder.emit(const RecorderStatus(phase: RecorderPhase.recording));
      await drain();
      expect(createCount, 1, reason: 'listening → recording 只切内容');
      expect(calls.where((c) => c.$1 == HudWindowMethod.status), hasLength(2));

      recorder.emit(const RecorderStatus(phase: RecorderPhase.stopped));
      await drain();
      verify(() => hud.hide()).called(1);
      expect(createCount, 1, reason: 'hide 不销毁窗口（上游 #484）');

      recorder.emit(const RecorderStatus(phase: RecorderPhase.listening));
      await drain();
      expect(createCount, 1, reason: '再次 show 必须复用同一子窗');
      verify(() => hud.show()).called(2);

      await keeper.dispose();
    });

    test('ready 握手补状态+主色调快照；finishSegment/restoreMain 落到正确对象', () async {
      final keeper = await build();
      recorder.current = const RecorderStatus(
        phase: RecorderPhase.recording,
        currentRecordingId: 'rec-1',
        segmentStartedAt: null,
        pauseReason: null,
      );
      recorder.emit(recorder.current);
      await drain();
      calls.clear();

      await mainHandler!(const MethodCall(HudWindowMethod.ready));
      expect(calls.map((c) => c.$1), containsAll([HudWindowMethod.status, HudWindowMethod.theme]));
      final statusPayload = calls.firstWhere((c) => c.$1 == HudWindowMethod.status).$2;
      expect((statusPayload as Map)['phase'], 'recording');
      expect((statusPayload)['currentRecordingId'], 'rec-1');
      expect(calls.firstWhere((c) => c.$1 == HudWindowMethod.theme).$2, AppThemeVariant.moon.name);

      await mainHandler!(const MethodCall(HudWindowMethod.finishSegment));
      expect(recorder.finishCalls, 1);

      await mainHandler!(const MethodCall(HudWindowMethod.restoreMain));
      expect(restoreCalls, 1);

      await keeper.dispose();
    });

    test('启动恢复基线非 stopped：init 主动补 show', () async {
      final keeper = await build(initial: const RecorderStatus(phase: RecorderPhase.listening));
      expect(createCount, 1, reason: '恢复监听早于 init 生效时 HUD 不能永远不出现');
      verify(() => hud.show()).called(1);
      await keeper.dispose();
    });

    test('电平/转写/设置变化即时推送；dispose 后不再有动作', () async {
      final keeper = await build();
      recorder.emit(const RecorderStatus(phase: RecorderPhase.listening));
      await drain();
      calls.clear();

      recorder.emitLevel(0.42);
      await drain();
      expect(calls.single, (HudWindowMethod.level, 0.42));

      recorder.emitTranscript(const [
        LiveUtterance(speaker: 2, text: '你好', start: Duration(milliseconds: 300), partial: true),
      ]);
      await drain();
      final transcript = calls.firstWhere((c) => c.$1 == HudWindowMethod.transcript).$2 as List;
      expect(transcript.single, containsPair('text', '你好'));

      settings.add(const AppSettings(themeVariant: AppThemeVariant.lamp));
      await drain();
      expect(calls.last, (HudWindowMethod.theme, AppThemeVariant.lamp.name));

      await keeper.dispose();
      final before = calls.length;
      final showsBefore = createCount;
      recorder.emit(const RecorderStatus(phase: RecorderPhase.stopped));
      recorder.emitLevel(0.9);
      await drain();
      expect(calls.length, before, reason: 'dispose 必须取消三条录音流订阅');
      expect(createCount, showsBefore);
    });
  });

  group('HudWindowProtocol', () {
    test('窗口参数识别与主色调解析', () {
      expect(isHudWindowArgument('hud:dark'), isTrue);
      expect(isHudWindowArgument(''), isFalse);
      expect(themeVariantFromArgument('hud:moon'), AppThemeVariant.moon);
      expect(themeVariantFromArgument('hud:unknown'), AppThemeVariant.lamp);
    });

    test('RecorderStatus 编解码往返（含空字段）', () {
      final status = RecorderStatus(
        phase: RecorderPhase.recording,
        currentRecordingId: 'rec-9',
        segmentStartedAt: DateTime.fromMillisecondsSinceEpoch(1764576000123),
        pauseReason: '磁盘不足',
      );
      final decoded = decodeRecorderStatus(encodeRecorderStatus(status));
      expect(decoded.phase, status.phase);
      expect(decoded.currentRecordingId, status.currentRecordingId);
      expect(decoded.segmentStartedAt, status.segmentStartedAt);
      expect(decoded.pauseReason, status.pauseReason);

      expect(decodeRecorderStatus(null).phase, RecorderPhase.stopped);
      expect(decodeRecorderStatus({'phase': 'no-such-phase'}).phase, RecorderPhase.stopped);
    });

    test('实时转写行编解码往返（字段缺失回落默认值）', () {
      const lines = [
        LiveUtterance(speaker: 1, text: '第一行', start: Duration(milliseconds: 1200), partial: false),
        LiveUtterance(speaker: 2, text: '第二行', start: Duration(milliseconds: 3400), partial: true),
      ];
      final decoded = decodeLiveUtterances(encodeLiveUtterances(lines));
      expect(decoded, hasLength(2));
      expect(decoded.first.speaker, 1);
      expect(decoded.first.text, '第一行');
      expect(decoded.first.start, const Duration(milliseconds: 1200));
      expect(decoded.last.partial, isTrue);
      expect(decodeLiveUtterances(null), isEmpty);
      expect(decodeLiveUtterances([<String, Object?>{}]).single.speaker, 1);
    });
  });
}
