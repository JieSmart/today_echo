/// App 级集成测试：onboarding 门控、今日 → 片段详情跳转。
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/ui/demo/demo.dart';

import 'helpers.dart';

void main() {
  testWidgets('未完成引导 → 显示引导；完成后 → 主界面', (tester) async {
    setWindowSize(tester, const Size(1280, 900));
    final backend = DemoBackend();
    await pumpApp(tester, backend);
    expect(find.text('隐私说明'), findsWidgets);

    // 快速走完引导。
    await tester.tap(find.byKey(const Key('onboarding-next')).hitTestable().first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('request-mic')).hitTestable().first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding-next')).hitTestable().first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('model-start')).hitTestable().first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding-finish')).hitTestable().first);
    await tester.pumpAndSettle();

    expect(find.text('已停止'), findsOneWidget);
  });

  testWidgets('今日时间轴点击片段 → 片段详情', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(900, 1000));
    await pumpApp(tester, backend);

    // 点击时间轴第一个片段（09:00 的已转写片段）。
    await tester.tap(find.text('09:00 – 09:03 · 3:12'));
    await tester.pumpAndSettle();

    expect(find.text('片段详情'), findsOneWidget);
  });
}
