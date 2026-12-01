/// 总结页测试：三态（空态 / 待生成清单 / 生成中三步 / 完成 Markdown）、
/// 重新生成、飞书链接、隐私面板四项与失败提示。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpt_markdown/gpt_markdown.dart';
import 'package:mocktail/mocktail.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import 'package:today_echo/ui/demo/demo.dart';
import 'package:today_echo/ui/pages/summary/summary_page.dart';
import 'package:today_echo/ui/providers/providers.dart';
import 'package:today_echo/ui/theme/theme.dart';

import 'helpers.dart';

class _MockSummaryController extends Mock implements SummaryController {}

/// watchDay 抛错的总结仓储（驱动 summaryAsync error 态）。
final class _FailingSummaryRepo implements SummaryRepository {
  @override
  Future<void> save(DailySummary summary) async {}
  @override
  Future<List<DailySummary>> all() async => const [];
  @override
  Future<DailySummary?> byDay(DateTime day) async => null;
  @override
  Stream<DailySummary?> watchDay(DateTime day) =>
      Stream<DailySummary?>.error(StateError('db corrupted'));
}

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
        Utterance(start: Duration.zero, end: Duration(seconds: 10), speaker: 1, text: '本周五之前完成联调。'),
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
    // 重新生成会覆盖上一版：先确认。
    expect(find.text('重新生成会覆盖当前总结'), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirm-regenerate')));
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

    // demo 种子数据已含今天的总结 → 完成态；点击「重新生成」并确认覆盖。
    await tester.tap(find.byKey(const Key('regenerate')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-regenerate')));
    // 对话框退场后再进入生成态；不能用 pumpAndSettle（生成态有无限转圈）。
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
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
    // 清掉种子数据：今天的 confirmed 片段与总结都不留。
    for (final recording in await backend.recordings.all()) {
      await backend.recordings.delete(recording.id);
    }
    backend.summaries.debugClear();
    await pumpPage(tester, const SummaryPage(), backend.overrides);

    expect(find.text('今天没有录到对话'), findsOneWidget);
    expect(find.text('没有可参与总结的文字稿，未调用模型。'), findsOneWidget);
    expect(find.byKey(const Key('back-to-today')), findsOneWidget);
  });

  testWidgets('历史日期可以补生成（当晚忘了点也有救）', (tester) async {
    final backend = await onboardedBackend();
    // 昨天播种 confirmed 片段但无总结 → 历史待生成形态。
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    _seedTriageClips(backend, yesterday);
    await pumpPage(tester, const SummaryPage(), backend.overrides);

    await tester.tap(find.byTooltip('前一天'));
    await tester.pumpAndSettle();

    // 日期已切换：不再是今天。
    expect(find.byKey(const Key('summary-markdown')), findsNothing);
    // 历史日期仍可补生成，按钮文案与「今天」区分。
    final generate = find.byKey(const Key('generate-now'));
    expect(generate, findsOneWidget);
    expect(tester.widget<prism.FilledButton>(generate).onPressed, isNotNull);
    expect(find.text('补生成这天的总结'), findsOneWidget);
    // 没有「正在生成」三步动画（还没点）。
    expect(find.byKey(const Key('sum-steps')), findsNothing);
  });

  testWidgets('宽屏（≥840）总结双栏：右栏固定 292 宽（_SumGrid Row 分支）', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(1200, 1000));
    await pumpPage(tester, const SummaryPage(), backend.overrides);

    // 宽屏走 Row + SizedBox(292) 分支。
    expect(
      find.byWidgetPredicate((w) => w is SizedBox && w.width == 292),
      findsOneWidget,
      reason: '右栏（隐私面板）应为固定 292 宽',
    );
    expect(find.byKey(const Key('priv-panel')), findsOneWidget);
  });

  testWidgets('summaryAsync error 态：显示加载失败文案，不崩溃', (tester) async {
    final backend = await onboardedBackend();
    // 用一个 watchDay 抛错的仓储替换（Provider override 直接换 repository）。
    final failing = _FailingSummaryRepo();
    // Riverpod 不允许同一 provider override 两次：过滤掉 backend 自带的同名 override。
    final others = backend.overrides
        .where((o) => o.toString().contains('SummaryRepository') == false)
        .toList();
    await pumpPage(tester, const SummaryPage(), [
      summaryRepositoryProvider.overrideWithValue(failing),
      ...others,
    ]);

    expect(find.textContaining('加载失败'), findsOneWidget);
    expect(find.byKey(const Key('summary-markdown')), findsNothing);
  });

  testWidgets('待生成：参与清单只列 confirmed 片段，隐私面板四项齐全', (tester) async {
    final backend = await onboardedBackend();
    // 种子数据里有今天的 confirmed 片段与总结；清掉后播种自己的三分类。
    for (final recording in await backend.recordings.all()) {
      await backend.recordings.delete(recording.id);
    }
    backend.summaries.debugClear();
    _seedTriageClips(backend, DateTime.now());

    await pumpPage(tester, const SummaryPage(), backend.overrides);

    // 清单只包含 confirmed 片段；pending / rejected 不出现。
    expect(find.byKey(const Key('part-item-sum-confirmed-1')), findsOneWidget);
    expect(find.text('周会讨论'), findsOneWidget);
    expect(find.text('闲聊片段'), findsNothing);
    expect(find.text('环境噪声'), findsNothing);
    // 蓝生成按钮（术语表小字已删：隐私面板已列术语表，不与布局重复）。
    expect(find.byKey(const Key('generate-now')), findsOneWidget);
    expect(find.textContaining('术语表会随文字稿一起发送'), findsNothing);
    // 隐私面板四项。
    expect(find.textContaining('1 段文字稿'), findsOneWidget);
    expect(find.textContaining('术语表'), findsWidgets);
    expect(find.text('音频文件（一个字节都没有）'), findsOneWidget);
    expect(find.text('文件路径或其他本地信息'), findsOneWidget);
    expect(find.textContaining('目标接口'), findsOneWidget);
    // 字数统计来自文字稿（10 个字）。
    expect(find.textContaining('约 10 字'), findsOneWidget);
    // footer 目标接口：demo 种子供应商启用 → 显示 模型 @ host。
    expect(find.textContaining('目标接口：demo-model @ demo.example.com'), findsOneWidget);
  });

  testWidgets('待生成：指派供应商停用时 footer 目标接口显示 -', (tester) async {
    final backend = await onboardedBackend();
    for (final recording in await backend.recordings.all()) {
      await backend.recordings.delete(recording.id);
    }
    backend.summaries.debugClear();
    _seedTriageClips(backend, DateTime.now());
    // demo 种子供应商停用：指派仍在，footer 不该装作可用。
    final file = await backend.llmConfig.load();
    final demo = file.providerById('demo')!;
    await backend.llmConfig.save(file.copyWith(providers: [demo.copyWith(enabled: false)]));

    await pumpPage(tester, const SummaryPage(), backend.overrides);

    expect(find.textContaining('目标接口：- @ -'), findsOneWidget);
  });

  testWidgets('生成中：三步依次点亮，完成后渲染总结', (tester) async {
    final controller = _MockSummaryController();
    final completer = Completer<DailySummary>();
    when(() => controller.generateNow(any())).thenAnswer((_) => completer.future);
    final backend = DemoBackend(summaryController: controller);
    for (final recording in await backend.recordings.all()) {
      await backend.recordings.delete(recording.id);
    }
    backend.summaries.debugClear();
    _seedTriageClips(backend, DateTime.now());

    await pumpPage(tester, const SummaryPage(), backend.overrides);

    await tester.tap(find.byKey(const Key('generate-now')));
    await tester.pump();
    expect(find.byKey(const Key('sum-steps')), findsOneWidget);
    expect(find.textContaining('组装今天的文字稿'), findsOneWidget);

    // 第一步完成后（1.5s）进入第二步。
    await tester.pump(const Duration(milliseconds: 1600));
    expect(find.text('发送文字至你配置的大模型'), findsOneWidget);

    // mock 控制器只返回 Future 不写仓库；补一次保存让总结流刷新。
    final today = DateTime.now();
    final day = DateTime(today.year, today.month, today.day);
    final saved = DailySummary(day: day, markdown: '## 生成好的总结', createdAt: DateTime.now());
    completer.complete(saved);
    await backend.summaries.save(saved);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('summary-markdown')), findsOneWidget);
    expect(find.textContaining('生成好的总结'), findsWidgets);
  });

  testWidgets('生成态按日期隔离：A 日生成中切到 B 日不显示「正在生成」（2026-10-21 走查 F12）', (tester) async {
    final controller = _MockSummaryController();
    final completer = Completer<DailySummary>();
    when(() => controller.generateNow(any())).thenAnswer((_) => completer.future);
    final backend = DemoBackend(summaryController: controller);
    for (final recording in await backend.recordings.all()) {
      await backend.recordings.delete(recording.id);
    }
    backend.summaries.debugClear();
    _seedTriageClips(backend, DateTime.now());

    await pumpPage(tester, const SummaryPage(), backend.overrides);
    await tester.tap(find.byKey(const Key('generate-now')));
    await tester.pump();
    expect(find.byKey(const Key('sum-steps')), findsOneWidget);

    // 切到昨天：生成动画不得错挂到昨天头上。
    await tester.tap(find.byTooltip('前一天'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sum-steps')), findsNothing);

    // 切回今天：生成动画仍在。
    await tester.tap(find.byTooltip('后一天'));
    await tester.pump();
    expect(find.byKey(const Key('sum-steps')), findsOneWidget);

    final today = DateTime.now();
    completer.complete(
      DailySummary(
        day: DateTime(today.year, today.month, today.day),
        markdown: '## 完成',
        createdAt: today,
      ),
    );
    await tester.pumpAndSettle();
  });

  testWidgets('生成失败显示错误信息，按钮保留可再次重试', (tester) async {
    var calls = 0;
    final controller = _MockSummaryController();
    when(() => controller.generateNow(any())).thenAnswer((_) async {
      calls++;
      throw Exception('额度不足');
    });
    final backend = DemoBackend(summaryController: controller);
    for (final recording in await backend.recordings.all()) {
      await backend.recordings.delete(recording.id);
    }
    backend.summaries.debugClear();
    _seedTriageClips(backend, DateTime.now());

    await pumpPage(tester, const SummaryPage(), backend.overrides);

    await tester.tap(find.byKey(const Key('generate-now')));
    await tester.pumpAndSettle();
    expect(find.textContaining('生成失败'), findsOneWidget);
    expect(find.byKey(const Key('generate-now')), findsOneWidget, reason: '失败后必须可重试');

    await tester.tap(find.byKey(const Key('generate-now')));
    await tester.pumpAndSettle();
    expect(calls, 2, reason: '第二次点击应真正再次调用生成');
    expect(find.textContaining('生成失败'), findsOneWidget);
  });

  testWidgets('未配置模型：显示引导卡与「去配置」入口', (tester) async {
    final backend = DemoBackend(
      llmConfigRepository: DemoLlmConfigRepository(const LlmConfigFile.empty()),
    );
    await backend.settings.save((await backend.settings.load()).copyWith(onboardingDone: true));

    await pumpPage(tester, const SummaryPage(), backend.overrides);

    expect(find.byKey(const Key('llm-key-hint')), findsOneWidget);
    expect(find.text('还没有配置大模型'), findsOneWidget);
    expect(find.byKey(const Key('go-llm-settings')), findsOneWidget);
  });

  testWidgets('飞书链接按钮弹出可复制的链接对话框', (tester) async {
    final backend = await onboardedBackend();
    await pumpPage(tester, const SummaryPage(), backend.overrides);

    await tester.tap(find.byKey(const Key('feishu-link')));
    await tester.pumpAndSettle();
    expect(find.text('飞书云文档链接'), findsOneWidget);
    expect(find.textContaining('feishu.cn'), findsWidgets);
  });

  testWidgets('复制飞书链接：顶部 Banner「已复制」提示（info 中性级，环 10 起）', (tester) async {
    final backend = await onboardedBackend();
    await pumpPage(tester, const SummaryPage(), backend.overrides);

    // Clipboard 走 platform channel：FakeAsync 里未 mock 的通道调用挂起，
    // 注册空 handler 让 await Clipboard.setData 完成。
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async => null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await tester.tap(find.byKey(const Key('feishu-link')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('复制链接'));
    // Clipboard 通道 await 在微任务完成，Banner 入场还有动画帧。
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('已复制到剪贴板'), findsOneWidget, reason: '复制反馈走顶部 Banner');
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
  });

  testWidgets('周视图：切到「本周回响」显示周标题与生成按钮，点击后渲染周总结', (tester) async {
    final backend = await onboardedBackend();
    await pumpPage(tester, const SummaryPage(), backend.overrides);

    expect(find.byKey(const Key('generate-weekly')), findsNothing);
    await tester.tap(find.text('本周回响'));
    await tester.pumpAndSettle();

    expect(find.textContaining('本周回响 ·'), findsOneWidget);
    expect(find.byKey(const Key('generate-weekly')), findsOneWidget);
    expect(find.byKey(const Key('weekly-summary-markdown')), findsNothing);

    await tester.tap(find.byKey(const Key('generate-weekly')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('weekly-summary-markdown')), findsOneWidget);
    expect(find.textContaining('本周的演示总结'), findsOneWidget);
  });

  testWidgets('周视图：切回每日后周总结内容消失', (tester) async {
    final backend = await onboardedBackend();
    await pumpPage(tester, const SummaryPage(), backend.overrides);

    await tester.tap(find.text('本周回响'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('generate-weekly')), findsOneWidget);

    await tester.tap(find.text('每日'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('generate-weekly')), findsNothing);
    expect(find.byKey(const Key('summary-markdown')), findsOneWidget);
  });

  testWidgets('Markdown 显式配色接线（M5）：明暗各验一次，配色逐项取 Prism 主题（无紫色回落）', (tester) async {
    // 用覆盖标题/代码块/链接/引用的富文本替换种子总结：显式配色字段全走查。
    final backend = await onboardedBackend();
    await backend.summaries.save(
      DailySummary(
        day: DateTime.now(),
        markdown:
            '# 大标题\n\n正文段落。\n\n> 引用段落\n\n'
            '```dart\nfinal x = 1;\n```\n\n[示例链接](https://example.com)\n\n- 列表项\n',
        createdAt: DateTime.now(),
      ),
    );

    for (final dark in [false, true]) {
      await pumpPage(
        tester,
        const SummaryPage(),
        backend.overrides,
        themeMode: dark ? prism.ThemeMode.dark : prism.ThemeMode.light,
      );

      final mdFinder = find.byKey(const Key('summary-markdown'));
      expect(mdFinder, findsOneWidget);
      // GptMarkdownTheme 必须显式存在（不接线会落 Material 回落主题）。
      expect(find.byType(GptMarkdownTheme), findsOneWidget);
      final themeData = tester.widget<GptMarkdownTheme>(find.byType(GptMarkdownTheme)).gptThemeData;
      final scheme = prism.ColorScheme.of(tester.element(mdFinder));
      // 明暗确实生效（主题数据按当前亮度解析）。
      expect(scheme.brightness, dark ? Brightness.dark : Brightness.light);

      // 标题/分割线/链接/行内代码/代码块/引用：逐项 == Prism ColorScheme。
      expect(themeData.h1!.color, scheme.onSurface);
      expect(themeData.h2!.color, scheme.onSurface);
      expect(themeData.h3!.color, scheme.onSurface);
      expect(themeData.h4!.color, scheme.onSurface);
      expect(themeData.h5!.color, scheme.onSurface);
      expect(themeData.h6!.color, scheme.onSurface);
      expect(themeData.hrLineColor, scheme.outline);
      // 链接 = 蓝文本：亮色走 recordingInk 档保正文 AA（§2.4#6，scheme.primary
      // 即种子本色 3.18:1），暗色用 recording 本色。
      expect(
        themeData.linkColor,
        dark ? EchoColors.recording : EchoColors.recordingInk,
        reason: '亮色链接须走 Ink 档（P2a）',
      );
      expect(themeData.inlineCode.color, scheme.onSurface);
      expect(themeData.inlineCode.backgroundColor, scheme.surfaceContainerHigh);
      expect(themeData.inlineCode.borderColor, scheme.outlineVariant);
      expect(themeData.inlineCode.fontFamily, EchoFonts.mono);
      expect(themeData.styleSheet.codeBlock!.backgroundColor, scheme.surfaceContainerHigh);
      expect(themeData.styleSheet.codeBlock!.borderColor, scheme.outlineVariant);
      expect(themeData.styleSheet.codeBlock!.textColor, scheme.onSurface);
      expect(themeData.styleSheet.codeBlock!.fontFamily, EchoFonts.mono);
      expect(themeData.styleSheet.blockQuote!.barColor, scheme.outline);
      expect(themeData.styleSheet.blockQuote!.textStyle!.color, scheme.onSurfaceVariant);
      // 环 13 前置（BACKLOG P2）：checkbox/table/alert 显式色，删桥后
      // 不落 M3 紫、不出现库默认绿/橙——逐项 == Prism 语义色通道。
      expect(
        themeData.styleSheet.checkbox!.checkedColor,
        dark ? EchoColors.jade : EchoColors.jadeDeep,
        reason: '勾选 = 青瓷确认语义，明暗配对 jade/jadeDeep',
      );
      expect(
        themeData.styleSheet.checkbox!.checkColor,
        dark ? EchoColors.night : EchoColors.paper,
        reason: '勾子与填充对比（夜墨/暖纸白）',
      );
      expect(themeData.styleSheet.checkbox!.uncheckedColor, scheme.outlineVariant);
      expect(themeData.styleSheet.table!.borderColor, scheme.outlineVariant);
      expect(themeData.styleSheet.table!.borderWidth, 1);
      expect(themeData.styleSheet.table!.headerBackground, scheme.surfaceContainerHigh);
      expect(themeData.styleSheet.table!.headerTextStyle!.fontWeight, FontWeight.w600);
      // alert 逐型映射语义色通道：note=青灰、tip=青瓷、important=蓝（亮色
      // Ink 档）、warning/caution=dangerInk（§2.2a 明暗配对）。
      expect(
        themeData.styleSheet.alert!.note!.color,
        dark ? EchoColors.slate : EchoColors.slateInk,
      );
      expect(themeData.styleSheet.alert!.tip!.color, dark ? EchoColors.jade : EchoColors.jadeDeep);
      expect(
        themeData.styleSheet.alert!.important!.color,
        dark ? EchoColors.recording : EchoColors.recordingInk,
        reason: '亮色 important 提醒标题须走 Ink 档（P2a）',
      );
      expect(
        themeData.styleSheet.alert!.warning!.color,
        dark ? EchoColors.danger : EchoColors.dangerInk,
      );
      expect(
        themeData.styleSheet.alert!.caution!.color,
        dark ? EchoColors.danger : EchoColors.dangerInk,
      );
      // 正文基底：GptMarkdown 的 style 参数显式接 onSurface + 衬线。
      final markdown = tester.widget<GptMarkdown>(mdFinder);
      expect(markdown.style!.color, scheme.onSurface);
      expect(markdown.style!.fontFamily, EchoFonts.serif);
      // 无 M3 紫色回落：scheme 由蓝种子生成，primary 不可能是 M3 基线紫。
      expect(scheme.primary, isNot(const Color(0xFF6750A4)));
    }
  });
}
