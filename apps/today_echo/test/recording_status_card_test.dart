/// 录音状态卡测试：四种状态显示与开关调用 controller、后处理进度与「立即处理」、
/// 录制中「结束本段」两态、textScaler 2.0 窄宽不溢出。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/l10n/app_localizations.dart';
import 'package:today_echo/ui/demo/demo.dart';
import 'package:today_echo/ui/pages/today/recording_status_card.dart';
import 'package:today_echo/ui/providers/providers.dart';

import 'helpers.dart';

Future<void> _pump(
  WidgetTester tester,
  DemoBackend backend, {
  List<Override> extra = const [],

  /// 传入时完全替代 backend.overrides（Riverpod 不允许同一 provider 覆盖
  /// 两次）：spy 类测试用 recorderControllerProvider 的 spy 替身，再补上
  /// 状态卡也依赖的 pipelineControllerProvider。
  List<Override>? overridesOnly,
  TextScaler? textScaler,
}) async {
  if (textScaler != null) {
    // 文字放大口径：手机窄宽 + textScaler 2.0（验收硬标准）。
    setWindowSize(tester, const Size(360, 800));
  }
  Widget home = const Scaffold(body: RecordingStatusCard());
  if (textScaler != null) {
    home = MediaQuery(
      data: MediaQueryData(textScaler: textScaler),
      child: home,
    );
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: overridesOnly ?? [...backend.overrides, ...extra],
      child: MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('初始即常驻监听：显示「监听中」与波形，按钮为停止监听', (tester) async {
    final backend = DemoBackend();
    await _pump(tester, backend);

    expect(find.text('监听中'), findsOneWidget);
    expect(find.byTooltip('停止监听'), findsOneWidget);
    expect(find.byKey(const Key('live-waveform')), findsOneWidget);
  });

  testWidgets('停止监听回到「监听中」；再次模拟人声进入录音中并计时', (tester) async {
    final backend = DemoBackend();
    await _pump(tester, backend);

    // 初始监听中；点开关 → 停止录音，仍保持监听（常驻形态）。
    await tester.tap(find.byTooltip('停止监听'));
    await tester.pumpAndSettle();
    expect(find.text('监听中'), findsOneWidget);

    // 模拟检测到人声：startListening 后 300ms 进入录音。
    await backend.recorder.startListening();
    await tester.pump(const Duration(milliseconds: 350)); // demo 300ms 后进入录音
    expect(find.text('录音中'), findsOneWidget);
    // 计时数字直接显示在状态行右侧（等宽计时，无「已录」前缀）。
    expect(find.byKey(const Key('toggle-listening')), findsOneWidget);

    // 再点一次 → 回到监听中。
    await tester.tap(find.byTooltip('停止监听'));
    await tester.pumpAndSettle();
    expect(find.text('监听中'), findsOneWidget);

    // 收尾：回到 stopped 取消演示电平定时器，避免悬挂。
    backend.recorder.debugSetStatus(RecorderStatus.stopped);
    await tester.pumpAndSettle();
  });

  testWidgets('暂停状态：显示「已暂停」与原因', (tester) async {
    final backend = DemoBackend();
    await _pump(tester, backend);
    backend.recorder.debugSetStatus(
      const RecorderStatus(phase: RecorderPhase.paused, pauseReason: '磁盘剩余空间不足'),
    );
    await tester.pumpAndSettle();

    expect(find.text('已暂停'), findsOneWidget);
    expect(find.text('原因：磁盘剩余空间不足'), findsOneWidget);
  });

  testWidgets('监听/暂停/停止：不显示「结束本段」按钮', (tester) async {
    final backend = DemoBackend();
    await _pump(tester, backend);

    // 初始监听中。
    expect(find.byKey(const Key('card-finish-segment')), findsNothing);

    // 暂停。
    backend.recorder.debugSetStatus(
      const RecorderStatus(phase: RecorderPhase.paused, pauseReason: '磁盘剩余空间不足'),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('card-finish-segment')), findsNothing);

    // 停止。
    backend.recorder.debugSetStatus(RecorderStatus.stopped);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('card-finish-segment')), findsNothing);
  });

  testWidgets('录制中：「结束本段」按钮出现，点击调用 finishSegment 不打断监听', (tester) async {
    final backend = DemoBackend();
    final spy = _SpyRecorderController(backend.recorder);
    await _pump(
      tester,
      backend,
      overridesOnly: [
        recorderControllerProvider.overrideWithValue(spy),
        pipelineControllerProvider.overrideWithValue(backend.pipeline),
      ],
    );

    backend.recorder.debugSetStatus(
      RecorderStatus(
        phase: RecorderPhase.recording,
        currentRecordingId: 'r1',
        segmentStartedAt: DateTime.now(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('card-finish-segment')), findsOneWidget);

    // 点击：finishSegment 被调且不触发停止监听；demo 语义下回监听中、按钮消失。
    await tester.tap(find.byKey(const Key('card-finish-segment')));
    await tester.pumpAndSettle();
    expect(spy.finishSegmentCalls, 1);
    expect(spy.stopListeningCalls, 0);
    expect(find.text('监听中'), findsOneWidget);
    expect(find.byKey(const Key('card-finish-segment')), findsNothing);

    // 收尾：回到 stopped 取消演示电平定时器，避免悬挂。
    backend.recorder.debugSetStatus(RecorderStatus.stopped);
    await tester.pumpAndSettle();
  });

  testWidgets('textScaler 2.0 + 手机窄宽（360）：录制态状态卡不溢出', (tester) async {
    final backend = DemoBackend();
    await _pump(tester, backend, textScaler: TextScaler.linear(2.0));

    backend.recorder.debugSetStatus(
      RecorderStatus(
        phase: RecorderPhase.recording,
        currentRecordingId: 'r1',
        segmentStartedAt: DateTime.now(),
      ),
    );
    await tester.pumpAndSettle();

    // 验收硬标准：放大文字 + 窄宽下状态卡（含计时/结束本段/开关）无溢出异常。
    expect(tester.takeException(), isNull);

    // 收尾：回到 stopped 取消演示电平定时器，避免悬挂。
    backend.recorder.debugSetStatus(RecorderStatus.stopped);
    await tester.pumpAndSettle();
  });

  testWidgets('后处理进度：显示待处理数，「立即处理」逐步消化待处理', (tester) async {
    final backend = DemoBackend();
    await _pump(tester, backend);

    backend.pipeline.debugSetPending(3);
    await tester.pumpAndSettle();

    expect(find.text('还有 3 段待处理'), findsOneWidget);
    await tester.tap(find.byKey(const Key('process-now')));
    // runNow 每 400ms 消化一段：先看到 2 段，再等全部消化完。
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('还有 2 段待处理'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.textContaining('待处理'), findsNothing);
  });

  testWidgets('监听状态流：broadcast 流在订阅后发出的状态会更新界面', (tester) async {
    final backend = DemoBackend();
    await _pump(tester, backend);
    backend.recorder.debugSetStatus(
      RecorderStatus(
        phase: RecorderPhase.recording,
        currentRecordingId: 'x',
        segmentStartedAt: DateTime.now(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('录音中'), findsOneWidget);
    // 收尾：回到 stopped 取消演示电平定时器，避免悬挂。
    backend.recorder.debugSetStatus(RecorderStatus.stopped);
    await tester.pumpAndSettle();
  });

  testWidgets('监听/录音中显示实时波形，停止（stopped）后隐藏', (tester) async {
    final backend = DemoBackend();
    await _pump(tester, backend);

    // 初始监听中：波形可见。
    expect(find.byKey(const Key('live-waveform')), findsOneWidget);

    await backend.recorder.startListening();
    await tester.pump(const Duration(milliseconds: 350)); // 进入录音
    expect(find.byKey(const Key('live-waveform')), findsOneWidget);

    // 停止监听回到监听中：波形仍在。
    await tester.tap(find.byTooltip('停止监听'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('live-waveform')), findsOneWidget);

    // 彻底停止（stopped）后隐藏。
    backend.recorder.debugSetStatus(RecorderStatus.stopped);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('live-waveform')), findsNothing);
  });

  testWidgets('电平流驱动波形滚动（非零电平到达后仍在界面）', (tester) async {
    final backend = DemoBackend();
    await _pump(tester, backend);
    backend.recorder.debugSetStatus(
      RecorderStatus(
        phase: RecorderPhase.recording,
        currentRecordingId: 'x',
        segmentStartedAt: DateTime.now(),
      ),
    );
    await tester.pumpAndSettle();

    // 演示控制器持续发 0.45 的电平：波形存在且不断重绘不报错。
    backend.recorder.debugSetLevel(0.9);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('live-waveform')), findsOneWidget);

    // 收尾：回到 stopped 取消演示电平定时器，避免悬挂。
    backend.recorder.debugSetStatus(RecorderStatus.stopped);
    await tester.pumpAndSettle();
  });
}

/// 包装 Demo 控制器记录方法调用（「结束本段」按钮的行为断言用，
/// 与 live_hud_test 的 spy 同款）。
final class _SpyRecorderController implements RecorderController {
  _SpyRecorderController(this._inner);

  final DemoRecorderController _inner;
  var stopListeningCalls = 0;
  var finishSegmentCalls = 0;

  @override
  RecorderStatus get current => _inner.current;

  @override
  Stream<RecorderStatus> get status => _inner.status;

  @override
  Stream<double> get levels => _inner.levels;

  @override
  Stream<List<LiveUtterance>> get liveTranscript => _inner.liveTranscript;

  @override
  Future<void> startListening() => _inner.startListening();

  @override
  Future<void> stopListening() {
    stopListeningCalls += 1;
    return _inner.stopListening();
  }

  @override
  Future<void> finishSegment() {
    finishSegmentCalls += 1;
    return _inner.finishSegment();
  }
}
