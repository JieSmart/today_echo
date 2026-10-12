/// 总结页测试：Markdown 渲染、重新生成、飞书链接、空态与「立即生成」、失败提示。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:today_echo/ui/demo/demo.dart';
import 'package:today_echo/ui/pages/summary/summary_page.dart';

import 'helpers.dart';

class _MockSummaryController extends Mock implements SummaryController {}

void main() {
  testWidgets('有总结时渲染 Markdown，提供重新生成与飞书链接', (tester) async {
    final backend = await onboardedBackend();
    await pumpPage(tester, const SummaryPage(), backend.overrides);

    expect(find.byKey(const Key('summary-markdown')), findsOneWidget);
    expect(find.textContaining('会议要点'), findsWidgets);
    expect(find.byKey(const Key('regenerate')), findsOneWidget);
    expect(find.byKey(const Key('feishu-link')), findsOneWidget);
  });

  testWidgets('重新生成调用 SummaryController.generateNow', (tester) async {
    var backend = await onboardedBackend();
    final controller = _MockSummaryController();
    when(() => controller.generateNow(any())).thenAnswer((invocation) async {
      final day = invocation.positionalArguments.first as DateTime;
      return DailySummary(day: day, markdown: '## 新总结', generatedAt: DateTime.now());
    });
    backend = DemoBackend(summaryController: controller);

    await pumpPage(tester, const SummaryPage(), backend.overrides);

    await tester.tap(find.byKey(const Key('regenerate')));
    await tester.pumpAndSettle();
    verify(() => controller.generateNow(any())).called(1);
  });

  testWidgets('空态显示「立即生成」，生成成功后渲染总结', (tester) async {
    final backend = await onboardedBackend();
    // 切到昨天（没有总结）。
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    await pumpPage(tester, const SummaryPage(), backend.overrides);
    await tester.tap(find.byTooltip('前一天'));
    await tester.pumpAndSettle();

    expect(find.text('今天还没有总结'), findsOneWidget);
    expect(find.byKey(const Key('generate-now')), findsOneWidget);

    await tester.tap(find.byKey(const Key('generate-now')));
    await tester.pumpAndSettle();
    // demo 控制器把新总结写进仓库 → 界面更新。
    final saved = await backend.summaries.byDay(yesterday);
    expect(saved, isNotNull);
  });

  testWidgets('生成失败显示错误信息', (tester) async {
    var backend = await onboardedBackend();
    final controller = _MockSummaryController();
    when(() => controller.generateNow(any())).thenThrow(Exception('额度不足'));
    backend = DemoBackend(summaryController: controller);

    await pumpPage(tester, const SummaryPage(), backend.overrides);
    await tester.tap(find.byTooltip('前一天'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('generate-now')));
    await tester.pumpAndSettle();
    expect(find.textContaining('生成失败'), findsOneWidget);
  });

  testWidgets('飞书链接按钮弹出可复制的链接对话框', (tester) async {
    final backend = await onboardedBackend();
    await pumpPage(tester, const SummaryPage(), backend.overrides);

    await tester.tap(find.byKey(const Key('feishu-link')));
    await tester.pumpAndSettle();
    expect(find.text('飞书云文档链接'), findsOneWidget);
    expect(find.textContaining('feishu.cn'), findsWidgets);
  });
}
