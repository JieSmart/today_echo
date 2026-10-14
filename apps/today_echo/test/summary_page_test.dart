/// 总结页测试：三态（空态 / 待生成清单 / 生成中三步 / 完成 Markdown）、
/// 重新生成、飞书链接、隐私面板四项与失败提示。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:today_echo/ui/demo/demo.dart';
import 'package:today_echo/ui/pages/summary/summary_page.dart';

import 'helpers.dart';

class _MockSummaryController extends Mock implements SummaryController {}

/// 给某一天播种三种三分类状态的片段（默认今天）。
void _seedTriageClips(DemoBackend backend, DateTime day) {
  final base = DateTime(day.year, day.month, day.day);
  Recording clip(String id, int hour, TriageStatus triage, String title) => Recording(
    id: id,
    startedAt: base.add(Duration(hours: hour)),
    duration: const Duration(minutes: 2),
    status: ProcessingStatus.completed,
    rawPath: '/demo/$id.wav',
    triage: triage,
    title: title,
  );

  backend.recordings
    ..put(clip('sum-confirmed-1', 9, TriageStatus.confirmed, '周会讨论'))
    ..put(clip('sum-pending-1', 11, TriageStatus.pending, '闲聊片段'))
    ..put(clip('sum-rejected-1', 13, TriageStatus.rejected, '环境噪声'));
  backend.transcripts.put(
    Transcript(
      recordingId: 'sum-confirmed-1',
      utterances: const [
        Utterance(
          start: Duration.zero,
          end: Duration(seconds: 10),
          speaker: 1,
          text: '本周五之前完成联调。',
        ),
      ],
    ),
  );
}

void main() {
  testWidgets('有总结时渲染衬线 Markdown，提供重新生成与飞书链接', (tester) async {
    final backend = await onboardedBackend();
    await pumpPage(tester, const SummaryPage(), backend.overrides);

    expect(find.byKey(const Key('summary-markdown')), findsOneWidget);
    expect(find.textContaining('会议要点'), findsWidgets);
    expect(find.byKey(const Key('regenerate')), findsOneWidget);
    expect(find.byKey(const Key('feishu-link')), findsOneWidget);
    // 已存本机小字 + 隐私面板。
    expect(find.textContaining('已存至本机'), findsOneWidget);
    expect(find.byKey(const Key('priv-panel')), findsOneWidget);
  });

  testWidgets('重新生成调用 SummaryController.generateNow', (tester) async {
    var backend = await onboardedBackend();
    final controller = _MockSummaryController();
    when(() => controller.generateNow(any())).thenAnswer((invocation) async {
      final day = invocation.positionalArguments.first as DateTime;
      return DailySummary(day: day, markdown: '## 新总结', createdAt: DateTime.now());
    });
    backend = DemoBackend(summaryController: controller);

    await pumpPage(tester, const SummaryPage(), backend.overrides);

    await tester.tap(find.byKey(const Key('regenerate')));
    await tester.pumpAndSettle();
    verify(() => controller.generateNow(any())).called(1);
  });

  testWidgets('重新生成有可见反馈：立即出现 sum-steps 三步动画，完成后回到总结', (tester) async {
    // 复现审查项「Regenerate 点击无任何可见反馈」：用挂起的 Future 模拟
    // 较慢的生成，点击后应立即切换到生成中三步动画而不是停在原总结。
    final completer = Completer<DailySummary>();
    final controller = _MockSummaryController();
    when(() => controller.generateNow(any())).thenAnswer((_) => completer.future);
    final backend = DemoBackend(summaryController: controller);

    await pumpPage(tester, const SummaryPage(), backend.overrides);

    // demo 种子数据已含今天的总结 → 完成态；点击「重新生成」。
    await tester.tap(find.byKey(const Key('regenerate')));
    await tester.pump();
    expect(find.byKey(const Key('sum-steps')), findsOneWidget);
    expect(find.textContaining('组装今天的文字稿'), findsOneWidget);

    // 生成完成 → 回到完成态渲染新总结。
    final saved = DailySummary(
      day: DateTime.now(),
      markdown: '## 重新生成的总结',
      createdAt: DateTime.now(),
    );
    completer.complete(saved);
    await backend.summaries.save(saved);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sum-steps')), findsNothing);
    expect(find.textContaining('重新生成的总结'), findsWidgets);
  });

  testWidgets('空态：无 confirmed 片段且无总结时显示空态文案与「回今天看看」', (tester) async {
    final backend = await onboardedBackend();
    // 切到昨天（没有总结、也没有 confirmed 片段）。
    await pumpPage(tester, const SummaryPage(), backend.overrides);
    await tester.tap(find.byTooltip('前一天'));
    await tester.pumpAndSettle();

    expect(find.text('今天没有录到对话'), findsOneWidget);
    expect(find.text('没有可参与总结的文字稿，未调用模型。'), findsOneWidget);
    expect(find.byKey(const Key('back-to-today')), findsOneWidget);
  });

  testWidgets('待生成：参与清单只列 confirmed 片段，隐私面板四项齐全', (tester) async {
    final backend = await onboardedBackend();
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    _seedTriageClips(backend, yesterday);

    await pumpPage(tester, const SummaryPage(), backend.overrides);
    await tester.tap(find.byTooltip('前一天'));
    await tester.pumpAndSettle();

    // 清单只包含 confirmed 片段；pending / rejected 不出现。
    expect(find.byKey(const Key('part-item-sum-confirmed-1')), findsOneWidget);
    expect(find.text('周会讨论'), findsOneWidget);
    expect(find.text('闲聊片段'), findsNothing);
    expect(find.text('环境噪声'), findsNothing);
    // 琥珀生成按钮 + 术语表小字。
    expect(find.byKey(const Key('generate-now')), findsOneWidget);
    expect(find.textContaining('术语表会随文字稿一起发送'), findsOneWidget);
    // 隐私面板四项。
    expect(find.textContaining('1 段文字稿'), findsOneWidget);
    expect(find.textContaining('术语表'), findsWidgets);
    expect(find.text('音频文件（一个字节都没有）'), findsOneWidget);
    expect(find.text('文件路径或其他本地信息'), findsOneWidget);
    expect(find.textContaining('目标接口'), findsOneWidget);
    // 字数统计来自文字稿（10 个字）。
    expect(find.textContaining('约 10 字'), findsOneWidget);
  });

  testWidgets('生成中：三步依次点亮，完成后渲染总结', (tester) async {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final controller = _MockSummaryController();
    final completer = Completer<DailySummary>();
    when(() => controller.generateNow(any())).thenAnswer((_) => completer.future);
    final backend = DemoBackend(summaryController: controller);
    _seedTriageClips(backend, yesterday);

    await pumpPage(tester, const SummaryPage(), backend.overrides);
    await tester.tap(find.byTooltip('前一天'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('generate-now')));
    await tester.pump();
    expect(find.byKey(const Key('sum-steps')), findsOneWidget);
    expect(find.textContaining('组装今天的文字稿'), findsOneWidget);

    // 第一步完成后（1.5s）进入第二步。
    await tester.pump(const Duration(milliseconds: 1600));
    expect(find.text('发送文字至你配置的大模型'), findsOneWidget);

    // mock 控制器只返回 Future 不写仓库；补一次保存让总结流刷新。
    final saved = DailySummary(day: yesterday, markdown: '## 生成好的总结', createdAt: DateTime.now());
    completer.complete(saved);
    await backend.summaries.save(saved);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('summary-markdown')), findsOneWidget);
    expect(find.textContaining('生成好的总结'), findsWidgets);
  });

  testWidgets('生成失败显示错误信息', (tester) async {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final controller = _MockSummaryController();
    when(() => controller.generateNow(any())).thenThrow(Exception('额度不足'));
    final backend = DemoBackend(summaryController: controller);
    _seedTriageClips(backend, yesterday);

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
