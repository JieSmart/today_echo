/// 录音状态卡测试：四种状态显示与开关调用 controller、后处理进度与「立即处理」。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/l10n/app_localizations.dart';
import 'package:today_echo/ui/demo/demo.dart';
import 'package:today_echo/ui/pages/today/recording_status_card.dart';

Future<void> _pump(
  WidgetTester tester,
  DemoBackend backend, {
  List<Override> extra = const [],
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [...backend.overrides, ...extra],
      child: MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: RecordingStatusCard()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('停止状态：显示「已停止」，按钮为开始监听', (tester) async {
    final backend = DemoBackend();
    await _pump(tester, backend);

    expect(find.text('已停止'), findsOneWidget);
    expect(find.byTooltip('开始监听'), findsOneWidget);
  });

  testWidgets('点击开关 → startListening → 监听中 → 录音中并计时', (tester) async {
    final backend = DemoBackend();
    await _pump(tester, backend);

    await tester.tap(find.byTooltip('开始监听'));
    await tester.pump(); // listening 状态发出
    expect(find.text('监听中'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 350)); // demo 300ms 后进入录音
    expect(find.text('录音中'), findsOneWidget);
    // 计时数字直接显示在状态行右侧（等宽计时，无「已录」前缀）。
    expect(find.byKey(const Key('toggle-listening')), findsOneWidget);

    // 再点一次 → 停止。
    await tester.tap(find.byTooltip('停止监听'));
    await tester.pumpAndSettle();
    expect(find.text('已停止'), findsOneWidget);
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

  testWidgets('监听/录音中显示实时波形，停止后隐藏', (tester) async {
    final backend = DemoBackend();
    await _pump(tester, backend);

    // 停止时无波形。
    expect(find.byKey(const Key('live-waveform')), findsNothing);

    await tester.tap(find.byTooltip('开始监听'));
    await tester.pump(); // listening
    expect(find.byKey(const Key('live-waveform')), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 350)); // 进入录音
    expect(find.byKey(const Key('live-waveform')), findsOneWidget);

    await tester.tap(find.byTooltip('停止监听'));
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
