/// LiveHud 组件测试：状态行（青瓷监听点 / 琥珀录制点 + 等宽计时递增）、
/// 波形、最近两行转写（LiveUtterance 契约）渲染与空态占位、点击恢复主
/// 窗口回调、暂停原因、停止按钮（监听中=停监听；录制中=+结束本段）、
/// 整窗拖动手势（pan 起手触发 onStartDrag，tap 路径不触发）。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/l10n/app_localizations.dart';
import 'package:today_echo/ui/demo/demo.dart';
import 'package:today_echo/ui/hud/live_hud.dart';
import 'package:today_echo/ui/providers/providers.dart';
import 'package:today_echo/ui/theme/theme.dart';

Future<void> _pump(
  WidgetTester tester,
  DemoBackend backend, {
  List<Override> extra = const [],
  VoidCallback? onRestoreMain,
  VoidCallback? onStartDrag,

  /// 传入时完全替代 backend.overrides（Riverpod 不允许同一 provider 覆盖
  /// 两次）：HUD 全部依赖都派生自 recorderControllerProvider，spy 类测试
  /// 只需覆盖它一个。
  List<Override>? overridesOnly,

  /// 默认关掉呼吸动画（「减少动态效果」），pumpAndSettle 才能结束；
  /// 呼吸动画自身的回归测试传 false。
  bool disableAnimations = true,
}) async {
  if (disableAnimations) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: overridesOnly ?? [...backend.overrides, ...extra],
      child: MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: LiveHud(
            onRestoreMain: onRestoreMain ?? () {},
            onStartDrag: onStartDrag,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('监听态：青瓷点 + 「监听中」 + 波形 + 空转写占位文案', (tester) async {
    final backend = DemoBackend();
    await _pump(tester, backend);

    expect(find.text('监听中'), findsOneWidget);
    expect(find.byKey(const Key('live-waveform')), findsOneWidget);
    expect(find.text('实时转写将在后处理完成后生成'), findsOneWidget);
    expect(find.byKey(const Key('hud-timer')), findsNothing);

    // 亮色测试环境：青瓷用 Deep 档（§2.8 亮色用 Deep/Ink 档保对比度）。
    final dot = tester.widget<Container>(
      find.byKey(const Key('hud-status-dot')),
    );
    expect((dot.decoration as BoxDecoration).color, EchoColors.jadeDeep);
  });

  testWidgets('最近两行转写（LiveUtterance）：三行只显示末尾两行，不显示占位', (tester) async {
    final backend = DemoBackend();
    await _pump(
      tester,
      backend,
      extra: [
        liveTranscriptProvider.overrideWith(
          (ref) => Stream.value(const [
            LiveUtterance(speaker: 1, text: '第一句话', start: Duration.zero),
            LiveUtterance(
              speaker: 1,
              text: '第二句话',
              start: Duration(seconds: 3),
            ),
            LiveUtterance(
              speaker: 2,
              text: '第三句话',
              start: Duration(seconds: 6),
              partial: true,
            ),
          ]),
        ),
      ],
    );

    expect(find.text('第一句话'), findsNothing);
    expect(find.text('第二句话'), findsOneWidget);
    expect(find.text('第三句话'), findsOneWidget);
    expect(find.text('实时转写将在后处理完成后生成'), findsNothing);
  });

  testWidgets('录制态：琥珀点 + 等宽计时随秒递增', (tester) async {
    final backend = DemoBackend();
    await _pump(tester, backend);

    backend.recorder.debugSetStatus(
      RecorderStatus(
        phase: RecorderPhase.recording,
        currentRecordingId: 'r1',
        // fakeAsync 的 zone clock 从真实当下起算，elapsed 随 pump 推进。
        segmentStartedAt: DateTime.now(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('录音中'), findsOneWidget);
    expect(find.byKey(const Key('hud-timer')), findsOneWidget);
    expect(find.text('0:00'), findsOneWidget);

    // 推进 2 秒：计时递增到 0:02（clock.now() 走 fake clock）。
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('0:02'), findsOneWidget);

    // 收尾：回到 stopped 取消演示电平定时器，避免悬挂。
    backend.recorder.debugSetStatus(RecorderStatus.stopped);
    await tester.pumpAndSettle();
  });

  testWidgets('呼吸点：停止后再录制不抛 multiple tickers（回归）', (tester) async {
    final backend = DemoBackend();
    await _pump(tester, backend, disableAnimations: false);

    // 第一次录制：呼吸点是 AnimatedBuilder（呼吸循环运行中，不能
    // pumpAndSettle，固定时长推进即可）。
    backend.recorder.debugSetStatus(
      RecorderStatus(phase: RecorderPhase.recording, currentRecordingId: 'r1'),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      tester.widget(find.byKey(const Key('hud-status-dot'))),
      isA<AnimatedBuilder>(),
    );

    // 停止：呼吸控制器拆掉，点回落静态容器。
    backend.recorder.debugSetStatus(RecorderStatus.stopped);
    await tester.pump();
    expect(
      tester.widget(find.byKey(const Key('hud-status-dot'))),
      isA<Container>(),
    );

    // 再次录制：此前在这里抛「multiple tickers were created」（Single
    // ticker 混入一生只发一个 ticker，且每次 build 重试重抛）；修复后
    // 呼吸点照常重建。
    backend.recorder.debugSetStatus(
      RecorderStatus(phase: RecorderPhase.recording, currentRecordingId: 'r2'),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      tester.widget(find.byKey(const Key('hud-status-dot'))),
      isA<AnimatedBuilder>(),
    );

    // 收尾：回 stopped 拆呼吸控制器与计时定时器，避免悬挂。
    backend.recorder.debugSetStatus(RecorderStatus.stopped);
    await tester.pump();
  });

  testWidgets('暂停态：显示「已暂停」与原因，无波形', (tester) async {
    final backend = DemoBackend();
    await _pump(tester, backend);

    backend.recorder.debugSetStatus(
      const RecorderStatus(
        phase: RecorderPhase.paused,
        pauseReason: '磁盘剩余空间不足',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('已暂停'), findsOneWidget);
    expect(find.text('原因：磁盘剩余空间不足'), findsOneWidget);
    expect(find.byKey(const Key('live-waveform')), findsNothing);

    backend.recorder.debugSetStatus(RecorderStatus.stopped);
    await tester.pumpAndSettle();
  });

  testWidgets('点击 HUD 本体 / 「打开主窗口」按钮都触发恢复回调', (tester) async {
    final backend = DemoBackend();
    var restored = 0;
    await _pump(tester, backend, onRestoreMain: () => restored++);

    // 点 HUD 内容区（占位文案处）→ 整块可点。
    await tester.tap(find.text('实时转写将在后处理完成后生成'));
    expect(restored, 1);

    // 点底部按钮。
    await tester.tap(find.byKey(const Key('hud-restore')));
    expect(restored, 2);
  });

  testWidgets('整窗拖动：位移超 touch slop 触发一次 onStartDrag；原地单击不触发', (tester) async {
    final backend = DemoBackend();
    var drags = 0;
    var restored = 0;
    await _pump(
      tester,
      backend,
      onRestoreMain: () => restored++,
      onStartDrag: () => drags++,
    );

    // 原地单击 HUD 内容区：tap 在竞技场胜出 → 恢复主窗，不触发拖动。
    await tester.tap(find.text('实时转写将在后处理完成后生成'));
    expect(restored, 1);
    expect(drags, 0);

    // 拖动 HUD 内容区：down 后分步 moveBy——slop 内不动，超过 slop 后
    // pan 胜出，恰好触发一次拖动回调；up 时 tap 已被否决（不误触恢复）。
    var gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('live-hud'))),
    );
    await gesture.moveBy(const Offset(6, 6)); // touch slop（18）内，pan 未胜出。
    expect(drags, 0);
    await gesture.moveBy(const Offset(30, 30)); // 超过 slop，pan 胜出。
    await gesture.up();
    await tester.pump();
    expect(drags, 1);
    expect(restored, 1);

    // 从按钮上起手拖动：整窗可拖，同样触发（按钮 tap 被竞技场否决）。
    gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('hud-restore'))),
    );
    await gesture.moveBy(const Offset(0, 40));
    await gesture.up();
    await tester.pump();
    expect(drags, 2);
    expect(restored, 1);
  });

  testWidgets('监听中：只有「停止监听」按钮，点击后停止监听', (tester) async {
    final backend = DemoBackend();
    final spy = _SpyRecorderController(backend.recorder);
    await _pump(
      tester,
      backend,
      overridesOnly: [recorderControllerProvider.overrideWithValue(spy)],
    );

    expect(find.byKey(const Key('hud-stop-listening')), findsOneWidget);
    expect(find.byKey(const Key('hud-finish-segment')), findsNothing);

    await tester.tap(find.byKey(const Key('hud-stop-listening')));
    await tester.pumpAndSettle();
    expect(spy.stopListeningCalls, 1);
    expect(spy.finishSegmentCalls, 0);

    // 收尾：回 stopped 取消演示电平定时器，避免悬挂。
    backend.recorder.debugSetStatus(RecorderStatus.stopped);
    await tester.pumpAndSettle();
  });

  testWidgets('录制中：「结束本段」+「停止监听」两个按钮，动作各自生效', (tester) async {
    final backend = DemoBackend();
    final spy = _SpyRecorderController(backend.recorder);
    var drags = 0;
    await _pump(
      tester,
      backend,
      overridesOnly: [recorderControllerProvider.overrideWithValue(spy)],
      onStartDrag: () => drags++,
    );

    backend.recorder.debugSetStatus(
      RecorderStatus(phase: RecorderPhase.recording, currentRecordingId: 'r1'),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('hud-stop-listening')), findsOneWidget);
    expect(find.byKey(const Key('hud-finish-segment')), findsOneWidget);

    // 结束本段：finishSegment 被调，状态回监听（demo 语义），按钮消失。
    await tester.tap(find.byKey(const Key('hud-finish-segment')));
    await tester.pumpAndSettle();
    expect(spy.finishSegmentCalls, 1);
    expect(spy.stopListeningCalls, 0);
    expect(find.byKey(const Key('hud-finish-segment')), findsNothing);
    expect(find.byKey(const Key('hud-stop-listening')), findsOneWidget);

    // 停止监听。
    await tester.tap(find.byKey(const Key('hud-stop-listening')));
    await tester.pumpAndSettle();
    expect(spy.stopListeningCalls, 1);

    // 按钮点击是 tap 路径（原地松手），不触发整窗拖动。
    expect(drags, 0);

    // 收尾：回 stopped 清掉演示定时器。
    backend.recorder.debugSetStatus(RecorderStatus.stopped);
    await tester.pumpAndSettle();
  });

  testWidgets('暂停态：只有「停止监听」；停止态：两个按钮都没有', (tester) async {
    final backend = DemoBackend();
    await _pump(tester, backend);

    backend.recorder.debugSetStatus(
      const RecorderStatus(
        phase: RecorderPhase.paused,
        pauseReason: '磁盘剩余空间不足',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('hud-stop-listening')), findsOneWidget);
    expect(find.byKey(const Key('hud-finish-segment')), findsNothing);

    backend.recorder.debugSetStatus(RecorderStatus.stopped);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('hud-stop-listening')), findsNothing);
    expect(find.byKey(const Key('hud-finish-segment')), findsNothing);
  });
}

/// 包装 Demo 控制器记录方法调用（HUD 停止按钮的行为断言用）。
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
