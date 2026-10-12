/// 引导流程测试：三步完成 → onboardingDone 写入 → 进入主界面。
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/ui/demo/demo.dart';

import 'helpers.dart';

void main() {
  testWidgets('未完成引导时显示引导页，可逐步完成', (tester) async {
    final backend = DemoBackend();
    await pumpApp(tester, backend);

    // 第 1 步：隐私说明。
    expect(find.text('隐私说明'), findsOneWidget);
    await tester.tap(find.byKey(const Key('onboarding-next')).hitTestable().first);
    await tester.pumpAndSettle();

    // 第 2 步：麦克风权限。
    expect(find.text('麦克风权限'), findsOneWidget);
    // 未授权前「下一步」不可用。
    final nextButton = tester.widget<FilledButton>(
      find.byKey(const Key('onboarding-next')).hitTestable().first,
    );
    expect(nextButton.onPressed, isNull);
    await tester.tap(find.byKey(const Key('request-mic')).hitTestable().first);
    await tester.pumpAndSettle();
    expect(find.text('麦克风已授权'), findsOneWidget);

    await tester.tap(find.byKey(const Key('onboarding-next')).hitTestable().first);
    await tester.pumpAndSettle();

    // 第 3 步：下载模型。
    await tester.tap(find.byKey(const Key('onboarding-download')).hitTestable().first);
    await tester.pumpAndSettle();
    expect(find.text('模型已就绪'), findsOneWidget);

    await tester.tap(find.byKey(const Key('onboarding-finish')).hitTestable().first);
    await tester.pumpAndSettle();

    // onboardingDone 已写入，主界面出现。
    final settings = await backend.settings.load();
    expect(settings.onboardingDone, isTrue);
    expect(find.text('已停止'), findsOneWidget);
  });

  testWidgets('gateway 被调用申请麦克风与通知权限', (tester) async {
    final backend = DemoBackend();
    await pumpApp(tester, backend);

    await tester.tap(find.byKey(const Key('onboarding-next')).hitTestable().first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('request-mic')).hitTestable().first);
    await tester.pumpAndSettle();

    expect(backend.permissions.requestedMicrophone, isTrue);
    expect(backend.permissions.requestedNotifications, isTrue);
  });

  testWidgets('已完成引导时直接进入主界面', (tester) async {
    final backend = await onboardedBackend();
    await pumpApp(tester, backend);

    expect(find.text('隐私说明'), findsNothing);
    expect(find.text('已停止'), findsOneWidget);
  });
}
