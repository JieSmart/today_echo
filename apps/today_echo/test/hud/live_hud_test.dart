/// LiveHud 组件测试：状态行（青瓷监听点 / 琥珀录制点 + 等宽计时递增）、
/// 波形、实时转写滚动区（LiveUtterance 契约渲染、partial 行亮色 + 打字
/// 光标、自动滚底与手动上滚暂停跟随）与空态占位、点击恢复主窗口回调、
/// 暂停原因、「结束本段」按钮（仅录制中）、HUD 不提供「停止监听」（防
/// 误触回归）、整窗拖动手势（pan 起手触发 onStartDrag，tap 路径不触发）。
library;

import 'dart:async';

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
import 'package:today_echo/ui/widgets/blinking_caret.dart';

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
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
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
          body: LiveHud(onRestoreMain: onRestoreMain ?? () {}, onStartDrag: onStartDrag),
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
    expect(find.text('检测到人声会自动开始录音，实时字幕随录音显示'), findsOneWidget);
    expect(find.byKey(const Key('hud-timer')), findsNothing);

    // 亮色测试环境：青瓷用 Deep 档（§2.8 亮色用 Deep/Ink 档保对比度）。
    final dot = tester.widget<Container>(find.byKey(const Key('hud-status-dot')));
    expect((dot.decoration as BoxDecoration).color, EchoColors.jadeDeep);
  });

  testWidgets('实时转写（LiveUtterance）：全部行显示，partial 行亮色 + 打字光标', (tester) async {
    final backend = DemoBackend();
    await _pump(
      tester,
      backend,
      extra: [
        liveTranscriptProvider.overrideWith(
          (ref) => Stream.value(const [
            LiveUtterance(speaker: 1, text: '第一句话', start: Duration.zero),
            LiveUtterance(speaker: 1, text: '第二句话', start: Duration(seconds: 3)),
            LiveUtterance(speaker: 2, text: '第三句话', start: Duration(seconds: 6), partial: true),
          ]),
        ),
      ],
    );

    // 全部行都显示（不再是「最近两行」）。行是 Text.rich（partial 行带
    // 光标 span），find.text 需 findRichText；带 WidgetSpan 的 partial 行
    // 用 textContaining 匹配。
    expect(find.text('第一句话', findRichText: true), findsOneWidget);
    expect(find.text('第二句话', findRichText: true), findsOneWidget);
    expect(find.textContaining('第三句话', findRichText: true), findsOneWidget);
    // 只有末尾 partial 行带打字光标；已定稿行不带。
    expect(find.byType(BlinkingCaret), findsOneWidget);
    expect(find.text('检测到人声会自动开始录音，实时字幕随录音显示'), findsNothing);
  });

  testWidgets('字幕滚动区：行数超出可视高度时贴底显示最新行（自动滚底）', (tester) async {
    final backend = DemoBackend();
    final many = [
      for (var i = 0; i < 40; i++)
        LiveUtterance(
          speaker: 1,
          text: '第 ${i + 1} 句话',
          start: Duration(seconds: i * 3),
        ),
    ];
    await _pump(
      tester,
      backend,
      extra: [liveTranscriptProvider.overrideWith((ref) => Stream.value(many))],
    );

    // 贴底：最新一行可见，最早一行被滚出视口（ListView 懒构建找不到）。
    expect(find.text('第 40 句话'), findsOneWidget);
    expect(find.text('第 1 句话'), findsNothing);
  });

  testWidgets('字幕滚动区：用户上滚后暂停跟随，新行不强制回底', (tester) async {
    final backend = DemoBackend();
    final lines = StreamController<List<LiveUtterance>>.broadcast();
    addTearDown(lines.close);
    final many = [
      for (var i = 0; i < 40; i++)
        LiveUtterance(
          speaker: 1,
          text: '第 ${i + 1} 句话',
          start: Duration(seconds: i * 3),
        ),
    ];
    await _pump(
      tester,
      backend,
      extra: [liveTranscriptProvider.overrideWith((ref) => lines.stream)],
    );
    lines.add(many);
    await tester.pumpAndSettle();
    expect(find.text('第 40 句话'), findsOneWidget, reason: '初始贴底显示最新行');

    // 上滚一段：离开底部后暂停自动跟随。
    await tester.drag(
      find.byKey(const Key('hud-transcript')),
      const Offset(0, 120),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();

    // 新行到达：仍在用户停留的位置，不被强制拉回底部。
    lines.add([...many, LiveUtterance(speaker: 1, text: '第 41 句话', start: Duration(seconds: 123))]);
    await tester.pumpAndSettle();
    expect(find.text('第 41 句话'), findsNothing, reason: '上滚后不自动滚底');

    // 手动回到底部后恢复跟随：新行到达时自动滚到可见。fling 向上（负
    // dy = 手指上滑 = 内容向下滚 = 回到底部）。
    await tester.fling(
      find.byKey(const Key('hud-transcript')),
      const Offset(0, -4000),
      3000,
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    lines.add([...many, LiveUtterance(speaker: 1, text: '第 42 句话', start: Duration(seconds: 123))]);
    await tester.pumpAndSettle();
    expect(find.text('第 42 句话'), findsOneWidget, reason: '回到底部后恢复自动跟随');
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
    expect(tester.widget(find.byKey(const Key('hud-status-dot'))), isA<AnimatedBuilder>());

    // 停止：呼吸控制器拆掉，点回落静态容器。
    backend.recorder.debugSetStatus(RecorderStatus.stopped);
    await tester.pump();
    expect(tester.widget(find.byKey(const Key('hud-status-dot'))), isA<Container>());

    // 再次录制：此前在这里抛「multiple tickers were created」（Single
    // ticker 混入一生只发一个 ticker，且每次 build 重试重抛）；修复后
    // 呼吸点照常重建。
    backend.recorder.debugSetStatus(
      RecorderStatus(phase: RecorderPhase.recording, currentRecordingId: 'r2'),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.widget(find.byKey(const Key('hud-status-dot'))), isA<AnimatedBuilder>());

    // 收尾：回 stopped 拆呼吸控制器与计时定时器，避免悬挂。
    backend.recorder.debugSetStatus(RecorderStatus.stopped);
    await tester.pump();
  });

  testWidgets('暂停态：显示「已暂停」与原因，无波形', (tester) async {
    final backend = DemoBackend();
    await _pump(tester, backend);

    backend.recorder.debugSetStatus(
      const RecorderStatus(phase: RecorderPhase.paused, pauseReason: '磁盘剩余空间不足'),
    );
    await tester.pumpAndSettle();

    expect(find.text('已暂停'), findsOneWidget);
    expect(find.text('原因：磁盘剩余空间不足'), findsOneWidget);
    expect(find.byKey(const Key('live-waveform')), findsNothing);

    backend.recorder.debugSetStatus(RecorderStatus.stopped);
    await tester.pumpAndSettle();
  });

  testWidgets('点 HUD 本体不触发恢复；恢复只走「打开主窗口」按钮', (tester) async {
    final backend = DemoBackend();
    var restored = 0;
    await _pump(tester, backend, onRestoreMain: () => restored++);

    // 点 HUD 内容区（占位文案处）→ 本体无动作（2026-11-11 用户定：
    // 别「点哪儿都回主窗」）。
    await tester.tap(find.text('检测到人声会自动开始录音，实时字幕随录音显示'));
    expect(restored, 0);

    // 点右下「打开主窗口」按钮 → 恢复。
    await tester.tap(find.byKey(const Key('hud-restore')));
    expect(restored, 1);
  });

  testWidgets('整窗拖动：位移超 touch slop 触发一次 onStartDrag；原地单击不触发', (tester) async {
    final backend = DemoBackend();
    var drags = 0;
    var restored = 0;
    await _pump(tester, backend, onRestoreMain: () => restored++, onStartDrag: () => drags++);

    // 原地单击 HUD 内容区：本体无 tap 动作，也不触发拖动。
    await tester.tap(find.text('检测到人声会自动开始录音，实时字幕随录音显示'));
    expect(restored, 0);
    expect(drags, 0);

    // 拖动 HUD 内容区：down 后分步 moveBy——slop 内不动，超过 slop 后
    // pan 胜出，恰好触发一次拖动回调。
    var gesture = await tester.startGesture(tester.getCenter(find.byKey(const Key('live-hud'))));
    await gesture.moveBy(const Offset(6, 6)); // touch slop（18）内，pan 未胜出。
    expect(drags, 0);
    await gesture.moveBy(const Offset(30, 30)); // 超过 slop，pan 胜出。
    await gesture.up();
    await tester.pump();
    expect(drags, 1);
    expect(restored, 0);

    // 从按钮上起手拖动：整窗可拖，同样触发（按钮 tap 被竞技场否决）。
    gesture = await tester.startGesture(tester.getCenter(find.byKey(const Key('hud-restore'))));
    await gesture.moveBy(const Offset(0, 40));
    await gesture.up();
    await tester.pump();
    expect(drags, 2);
    expect(restored, 0);
  });

  testWidgets('监听中：无「停止监听」也无「结束本段」（停止监听防误触回归）', (tester) async {
    final backend = DemoBackend();
    final spy = _SpyRecorderController(backend.recorder);
    await _pump(
      tester,
      backend,
      overridesOnly: [recorderControllerProvider.overrideWithValue(spy)],
    );

    // 「停止监听」一次误触 = 之后所有天静默无录音，不放 HUD
    // （托盘菜单与主窗仍有入口）；监听态也不需要「结束本段」。
    expect(find.byKey(const Key('hud-stop-listening')), findsNothing);
    expect(find.byKey(const Key('hud-finish-segment')), findsNothing);
    expect(find.text('停止监听'), findsNothing);

    // 点 HUD 本体无任何动作，更不会停止监听。
    await tester.tap(find.text('检测到人声会自动开始录音，实时字幕随录音显示'));
    await tester.pumpAndSettle();
    expect(spy.stopListeningCalls, 0);
    expect(spy.finishSegmentCalls, 0);
  });

  testWidgets('录制中：只有「结束本段」，点击后收尾当前片段（不停止监听）', (tester) async {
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
    expect(find.byKey(const Key('hud-finish-segment')), findsOneWidget);
    expect(find.byKey(const Key('hud-stop-listening')), findsNothing);

    // 结束本段：finishSegment 被调，状态回监听（demo 语义），按钮消失。
    await tester.tap(find.byKey(const Key('hud-finish-segment')));
    await tester.pumpAndSettle();
    expect(spy.finishSegmentCalls, 1);
    expect(spy.stopListeningCalls, 0);
    expect(find.byKey(const Key('hud-finish-segment')), findsNothing);

    // 按钮点击是 tap 路径（原地松手），不触发整窗拖动。
    expect(drags, 0);

    // 收尾：回 stopped 清掉演示定时器。
    backend.recorder.debugSetStatus(RecorderStatus.stopped);
    await tester.pumpAndSettle();
  });

  testWidgets('暂停态 / 停止态：都没有「结束本段」与「停止监听」', (tester) async {
    final backend = DemoBackend();
    await _pump(tester, backend);

    backend.recorder.debugSetStatus(
      const RecorderStatus(phase: RecorderPhase.paused, pauseReason: '磁盘剩余空间不足'),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('hud-finish-segment')), findsNothing);
    expect(find.byKey(const Key('hud-stop-listening')), findsNothing);

    backend.recorder.debugSetStatus(RecorderStatus.stopped);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('hud-finish-segment')), findsNothing);
    expect(find.byKey(const Key('hud-stop-listening')), findsNothing);
  });
}

/// 包装 Demo 控制器记录方法调用（「结束本段」生效、且 HUD 路径不触发
/// 「停止监听」的断言用）。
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
