/// LiveHud 组件测试：状态行（青瓷监听点 / 蓝录制点 + 等宽计时递增）、
/// 置顶开关（默认置顶 pin / 点击切换 + 回调 / 不误触恢复）、波形、实时
/// 转写滚动区（LiveUtterance 契约渲染、partial 行亮色 + 打字光标、自动
/// 滚底与手动上滚暂停跟随）与空态占位、点击恢复主窗口回调、暂停原因、
/// 「结束本段」按钮（仅录制中）、HUD 不提供「停止监听」（防误触回归）、
/// 整窗拖动手势（pan 起手触发 onStartDrag，tap 路径不触发）。
///
/// 环 12：测试壳与生产一致（hud_sub_app.dart）——PrismApp 永远暗色、固定
/// standard 玻璃、不注册 Material 本地化委托也不包 Material 主题桥：
/// LiveHud 全 Prism，任何残留 Material 依赖点在这里都会当场断言，顺带
/// 验证「HUD 不需要 Material l10n」的环 13 清零前提。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import 'package:today_echo/l10n/app_localizations.dart';
import 'package:today_echo/ui/demo/demo.dart';
import 'package:today_echo/ui/hud/live_hud.dart';
import 'package:today_echo/ui/l10n/app_ui_localizations.dart';
import 'package:today_echo/ui/providers/providers.dart';
import 'package:today_echo/ui/theme/theme.dart';
import 'package:today_echo/ui/widgets/blinking_caret.dart';

Future<void> _pump(
  WidgetTester tester,
  DemoBackend backend, {
  List<Override> extra = const [],
  VoidCallback? onRestoreMain,
  VoidCallback? onStartDrag,
  ValueChanged<bool>? onPinnedChanged,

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
      child: prism.PrismApp(
        locale: const Locale('zh'),
        theme: EchoPrismTheme.dark(),
        darkTheme: EchoPrismTheme.dark(),
        themeMode: prism.ThemeMode.dark,
        // 与生产 hud_sub_app.dart 同构：HUD 固定 standard 玻璃。
        liquidGlass: prism.LiquidGlassQuality.standard,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          AppUiLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        // 与生产 hud_sub_app.dart 同构：覆盖 WidgetsApp 诊断 fallback
        // （红字黄双下划线），裸手写样式文本（计时等）走暗色主题 body。
        builder: (context, child) =>
            DefaultTextStyle(style: prism.AppTextStyle.body.of(context), child: child!),
        home: LiveHud(
          onRestoreMain: onRestoreMain ?? () {},
          onStartDrag: onStartDrag,
          onPinnedChanged: onPinnedChanged,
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

    // 暗色测试环境（HUD 永远暗色，与生产一致）：青瓷本色（UI.md §2.2a
    // 语义色显式通道，不落库绿）。
    final dot = tester.widget<Container>(find.byKey(const Key('hud-status-dot')));
    expect((dot.decoration as BoxDecoration).color, EchoColors.jade);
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

  testWidgets('录制态：蓝点 + 等宽计时随秒递增', (tester) async {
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

  testWidgets('HUD 底：夜墨纱填充 + 圆角 + 1px 描边（真玻璃在原生层）', (tester) async {
    final backend = DemoBackend();
    await _pump(tester, backend);

    // 2026-11-25 真玻璃试点：系统 NSVisualEffectView 在原生层出模糊与
    // 材质色，Flutter 只叠夜墨纱 0.70（用户定档）+ 圆角 + 1px 描边。
    expect(find.byType(prism.LiquidGlass), findsNothing);
    final boxes = tester.widgetList<DecoratedBox>(find.byType(DecoratedBox));
    final outlined = boxes
        .where((b) => b.decoration is BoxDecoration)
        .map((b) => b.decoration as BoxDecoration)
        .where((d) => d.border != null && d.color != null)
        .toList();
    expect(outlined, isNotEmpty);
    final deco = outlined.first;
    // 纱档：半透偏实（可读优先），玻璃模糊隐约透出。
    expect(deco.color!.a, closeTo(0.70, 0.01));
    expect(deco.borderRadius, isNotNull);
  });

  testWidgets('置顶开关：默认置顶（pin + 取消置顶），点击切换并回调', (tester) async {
    final backend = DemoBackend();
    final changes = <bool>[];
    await _pump(tester, backend, onPinnedChanged: changes.add);

    // 默认置顶 = 现状行为：pin（on）图标 + 「取消置顶」tooltip。
    expect(find.byKey(const Key('hud-pin-toggle')), findsOneWidget);
    expect(find.byIcon(LucideIcons.pin), findsOneWidget);
    expect(find.byIcon(LucideIcons.pinOff), findsNothing);
    expect(find.byTooltip('取消置顶'), findsOneWidget);

    // 点击 → 未置顶：pinOff + 回调 false + tooltip 换「悬浮置顶」。
    await tester.tap(find.byKey(const Key('hud-pin-toggle')));
    await tester.pump();
    expect(changes, [false]);
    expect(find.byIcon(LucideIcons.pin), findsNothing);
    expect(find.byIcon(LucideIcons.pinOff), findsOneWidget);
    expect(find.byTooltip('悬浮置顶'), findsOneWidget);

    // 再点 → 回置顶：回调 true。
    await tester.tap(find.byKey(const Key('hud-pin-toggle')));
    await tester.pump();
    expect(changes, [false, true]);
    expect(find.byIcon(LucideIcons.pin), findsOneWidget);
    expect(find.byIcon(LucideIcons.pinOff), findsNothing);
    expect(find.byTooltip('取消置顶'), findsOneWidget);
  });

  testWidgets('点置顶开关不触发恢复主窗口，也不触发拖动', (tester) async {
    final backend = DemoBackend();
    var restored = 0;
    var drags = 0;
    await _pump(tester, backend, onRestoreMain: () => restored++, onStartDrag: () => drags++);

    await tester.tap(find.byKey(const Key('hud-pin-toggle')));
    await tester.pump();
    expect(restored, 0, reason: '置顶开关是按钮 tap 路径，不得触发恢复主窗');
    expect(drags, 0, reason: '原地点击不得触发整窗拖动');
  });

  testWidgets('开始监听重置置顶：取消置顶后 stopped→listening 回到 pin 并回调 true', (tester) async {
    final backend = DemoBackend();
    final changes = <bool>[];
    await _pump(tester, backend, onPinnedChanged: changes.add);

    // DemoBackend 默认监听态：先落到 stopped，再测「开始监听」转移。
    backend.recorder.debugSetStatus(RecorderStatus.stopped);
    await tester.pump();
    await tester.pump();
    changes.clear();

    // 手动取消置顶。
    await tester.tap(find.byKey(const Key('hud-pin-toggle')));
    await tester.pump();
    expect(find.byIcon(LucideIcons.pinOff), findsOneWidget);
    changes.clear();

    // 开始监听（stopped → listening）：置顶自动回到开。两拍：流事件
    // 入队一拍、provider 重建一拍（监听态有演示电平定时器，不能
    // pumpAndSettle）。
    backend.recorder.debugSetStatus(const RecorderStatus(phase: RecorderPhase.listening));
    await tester.pump();
    await tester.pump();
    expect(find.byIcon(LucideIcons.pin), findsOneWidget);
    expect(find.byIcon(LucideIcons.pinOff), findsNothing);
    expect(changes, [true], reason: '每次开始监听都应重置置顶并推原生');

    // 收尾回 stopped，避免演示电平定时器悬挂。
    backend.recorder.debugSetStatus(RecorderStatus.stopped);
    await tester.pumpAndSettle();
  });

  testWidgets('非开始转移不重置置顶：listening→recording 保持取消置顶', (tester) async {
    final backend = DemoBackend();
    final changes = <bool>[];
    await _pump(
      tester,
      backend,
      onPinnedChanged: changes.add,
      // 直接以监听态起泵（HUD engine 快照恢复场景）：首帧不重置。只覆盖
      // recorderStatusProvider（extra），backend.overrides 的控制器装配保留。
      extra: [
        recorderStatusProvider.overrideWith(
          (ref) => Stream.value(const RecorderStatus(phase: RecorderPhase.listening)),
        ),
      ],
    );

    // 监听态起泵：保持手动取消置顶（不回调重置）。
    await tester.tap(find.byKey(const Key('hud-pin-toggle')));
    await tester.pump();
    expect(find.byIcon(LucideIcons.pinOff), findsOneWidget);
    changes.clear();

    // listening → recording：不是「开始监听」，置顶保持关。
    backend.recorder.debugSetStatus(
      const RecorderStatus(phase: RecorderPhase.recording, currentRecordingId: 'r1'),
    );
    await tester.pump();
    expect(find.byIcon(LucideIcons.pinOff), findsOneWidget);
    expect(changes, isEmpty, reason: '监听中转录制不重置置顶');

    // 收尾回 stopped，避免演示电平定时器悬挂。
    backend.recorder.debugSetStatus(RecorderStatus.stopped);
    await tester.pumpAndSettle();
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
