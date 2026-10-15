/// LiveHud 组件测试：状态行（青瓷监听点 / 琥珀录制点 + 等宽计时递增）、
/// 波形、最近两行转写（LiveUtterance 契约）渲染与空态占位、点击恢复主
/// 窗口回调、暂停原因。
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
}) async {
  // 呼吸动画与 pumpPage 一致地关掉（「减少动态效果」），pumpAndSettle 才能结束。
  tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
    disableAnimations: true,
  );
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [...backend.overrides, ...extra],
      child: MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: LiveHud(onRestoreMain: onRestoreMain ?? () {})),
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
    final dot = tester.widget<Container>(find.byKey(const Key('hud-status-dot')));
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
            LiveUtterance(speaker: 1, text: '第二句话', start: Duration(seconds: 3)),
            LiveUtterance(speaker: 2, text: '第三句话', start: Duration(seconds: 6), partial: true),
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
}
