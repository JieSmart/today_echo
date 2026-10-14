/// 引导流程测试：隐私 → 麦克风权限 → 本机语音模型（环境检查、默认推荐中档、下载）→ 开始使用。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/ui/demo/demo.dart';

import 'helpers.dart';

void main() {
  testWidgets('三步完成引导：环境检查后推荐中档，下载完成才出现「开始使用」', (tester) async {
    setWindowSize(tester, const Size(1280, 900));
    final backend = DemoBackend();
    await pumpApp(tester, backend);

    expect(find.text('隐私说明'), findsWidgets);
    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pumpAndSettle();

    // 第 2 步：未授权时只有「授权麦克风」，没有「下一步」。
    expect(find.text('麦克风权限'), findsWidgets);
    expect(find.byKey(const Key('onboarding-next')), findsNothing);
    await tester.tap(find.byKey(const Key('request-mic')));
    await tester.pumpAndSettle();
    expect(find.text('麦克风已授权'), findsOneWidget);
    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pumpAndSettle();

    // 第 3 步：环境检查结果与推荐档位。
    expect(find.text('本机语音模型'), findsWidgets);
    expect(find.text('GitHub 可用'), findsOneWidget);
    expect(find.text('60.2 GB 可用'), findsOneWidget);
    expect(find.text('24 GB'), findsOneWidget);
    expect(find.text('macOS 26.6 · Apple M4 Pro'), findsOneWidget);
    expect(find.text('推荐'), findsOneWidget);
    expect(find.text('开始下载 277 MB'), findsOneWidget);
    expect(find.byKey(const Key('onboarding-finish')), findsNothing);

    await tester.tap(find.byKey(const Key('model-start')));
    await tester.pumpAndSettle();
    expect(find.text('模型已就绪'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);

    await tester.tap(find.byKey(const Key('onboarding-finish')));
    await tester.pumpAndSettle();
    expect((await backend.settings.load()).onboardingDone, isTrue);
    expect(find.text('监听中'), findsWidgets); // 状态胶囊 + 状态卡（demo 常驻监听）
  });

  testWidgets('授权按钮调用 gateway 申请麦克风与通知权限', (tester) async {
    final backend = DemoBackend();
    await pumpApp(tester, backend);
    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('request-mic')));
    await tester.pumpAndSettle();
    expect(backend.permissions.requestedMicrophone, isTrue);
    expect(backend.permissions.requestedNotifications, isTrue);
  });

  testWidgets('返回按钮回到上一步', (tester) async {
    final backend = DemoBackend();
    await pumpApp(tester, backend);
    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('上一步'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('onboarding-next')), findsOneWidget);
    expect(find.byTooltip('上一步'), findsNothing);
  });

  testWidgets('已完成引导时直接进入主界面', (tester) async {
    final backend = await onboardedBackend();
    await pumpApp(tester, backend);
    expect(find.text('隐私说明'), findsNothing);
    expect(find.text('监听中'), findsWidgets); // 状态胶囊 + 状态卡（demo 常驻监听）
  });

  testWidgets('窄屏（手机）下引导模型页不溢出', (tester) async {
    setWindowSize(tester, const Size(390, 844));
    final backend = DemoBackend();
    await pumpApp(tester, backend);
    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('request-mic')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(Key('tier-${ModelTier.high.name}')), findsOneWidget);
  });
}
