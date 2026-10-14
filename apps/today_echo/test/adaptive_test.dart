/// 平台适配测试：窄屏底部 NavigationBar，宽屏（≥ 840）侧边栏 NavigationRail。
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  testWidgets('窄屏使用底部 NavigationBar', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(600, 900));
    await pumpApp(tester, backend);

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.text('今天'), findsWidgets);
  });

  testWidgets('宽屏使用侧边栏 NavigationRail', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(1200, 800));
    await pumpApp(tester, backend);

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('底部导航切换 Tab', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(600, 900));
    await pumpApp(tester, backend);

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    expect(find.text('静音停止时长'), findsOneWidget);

    await tester.tap(find.text('搜索'));
    await tester.pumpAndSettle();
    expect(find.text('请输入至少 1 个字符'), findsOneWidget);
  });

  testWidgets('侧栏徽标：有待确认片段时「今天」显示数字徽标', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(1200, 800));
    await pumpApp(tester, backend);

    // demo 种子数据含 1 段待确认（40 天前）→ 徽标显示 1。
    expect(find.descendant(of: find.byType(Badge), matching: find.text('1')), findsOneWidget);
    // 今天已有总结（种子数据）→「总结」tab 不显示已确认徽标。
    expect(find.byType(Badge), findsOneWidget);
  });

  testWidgets('底栏徽标：窄屏同样显示待确认数字徽标', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(600, 900));
    await pumpApp(tester, backend);

    expect(find.descendant(of: find.byType(Badge), matching: find.text('1')), findsOneWidget);
    expect(find.byType(Badge), findsOneWidget);
  });

  testWidgets('徽标：当天没有总结时「总结」显示已确认段数徽标', (tester) async {
    final backend = await onboardedBackend();
    // 清掉种子总结 →「总结」tab 显示已确认段数（demo 有 1 段已确认）。
    backend.summaries.debugClear();
    setWindowSize(tester, const Size(1200, 800));
    await pumpApp(tester, backend);

    // 待确认 1 + 已确认 1（当天无总结）→ 两个徽标，都显示 1。
    expect(find.descendant(of: find.byType(Badge), matching: find.text('1')), findsNWidgets(2));
  });
}
