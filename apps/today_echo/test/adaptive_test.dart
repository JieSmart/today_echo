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
}
