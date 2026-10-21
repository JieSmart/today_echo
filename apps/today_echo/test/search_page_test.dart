/// 搜索页测试：防抖、按天分组 + 片段卡片聚合命中句、结果高亮与跳转定位、空结果。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'package:today_echo/l10n/app_localizations.dart';
import 'package:today_echo/ui/demo/demo.dart';
import 'package:today_echo/ui/pages/search/search_page.dart';

import 'helpers.dart';

Future<void> _pumpWithRouter(WidgetTester tester, DemoBackend backend) async {
  // 用完整 App（含 go_router）验证点击结果跳转。
  setWindowSize(tester, const Size(900, 1000));
  await pumpApp(tester, backend);
  // 进入搜索 Tab。
  await tester.tap(find.text('搜索'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('单列版式：不再有左 380 搜索栏，内容限宽 ~720 居中', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(1200, 1000));
    await pumpApp(tester, backend);
    await tester.tap(find.text('搜索'));
    await tester.pumpAndSettle();

    // 结构断言：不再有「左 380 固定宽搜索栏」双栏版式。
    expect(find.byWidgetPredicate((w) => w is SizedBox && w.width == 380), findsNothing);
    expect(
      find.byWidgetPredicate((w) => w is ConstrainedBox && w.constraints.maxWidth == 720),
      findsOneWidget,
    );
  });

  testWidgets('空态给「试一试」建议 chips，点击直接填入并检索', (tester) async {
    final backend = await onboardedBackend();
    await _pumpWithRouter(tester, backend);

    // 查询为空时显示建议行。
    expect(find.text('试一试：'), findsOneWidget);
    expect(find.text('数字人'), findsOneWidget);

    // 点击建议 chip：立即检索（不走防抖）。demo 种子数据里有「数字人」的转写。
    await tester.tap(find.text('数字人'));
    await tester.pumpAndSettle();
    expect(find.text('试一试：'), findsNothing);
    expect(find.textContaining('命中'), findsWidgets);
  });

  testWidgets('输入未满 300ms 时不触发检索，防抖后出现结果', (tester) async {
    final backend = await onboardedBackend();
    await _pumpWithRouter(tester, backend);

    await tester.enterText(find.byKey(const Key('search-field')), '转写');
    // 防抖期内（< 300ms）仍显示空态建议（结果未刷新）。
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('试一试：'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('试一试：'), findsNothing);
    expect(find.textContaining('转写'), findsWidgets);
  });

  testWidgets('无命中时显示空态', (tester) async {
    final backend = await onboardedBackend();
    await _pumpWithRouter(tester, backend);

    await tester.enterText(find.byKey(const Key('search-field')), '不存在的词组');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(find.text('没有找到相关内容'), findsOneWidget);
  });

  testWidgets('结果按天分组，片段卡片聚合命中句并可展开全部', (tester) async {
    final backend = await onboardedBackend();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    backend.recordings
      ..put(
        Recording(
          id: 'g-today',
          startedAt: today.add(const Duration(hours: 9)),
          duration: const Duration(minutes: 2),
          status: ProcessingStatus.completed,
          rawPath: '/demo/g-today.wav',
          triage: TriageStatus.confirmed,
          title: '商务合同评审',
        ),
      )
      ..put(
        Recording(
          id: 'g-yesterday',
          startedAt: yesterday.add(const Duration(hours: 15)),
          duration: const Duration(minutes: 1),
          status: ProcessingStatus.completed,
          rawPath: '/demo/g-yesterday.wav',
          title: '合同签署提醒',
        ),
      );
    backend.transcripts
      ..put(
        const Transcript(
          recordingId: 'g-today',
          utterances: [
            Utterance(
              start: Duration.zero,
              end: Duration(seconds: 8),
              speaker: 1,
              text: '先过一遍合同的付款条款。',
            ),
            Utterance(
              start: Duration(seconds: 8),
              end: Duration(seconds: 16),
              speaker: 2,
              text: '合同的违约责任需要法务确认。',
            ),
            Utterance(
              start: Duration(seconds: 16),
              end: Duration(seconds: 24),
              speaker: 1,
              text: '其他议题下次再说。',
            ),
            Utterance(
              start: Duration(seconds: 24),
              end: Duration(seconds: 30),
              speaker: 1,
              text: '合同附件明天归档。',
            ),
          ],
        ),
      )
      ..put(
        const Transcript(
          recordingId: 'g-yesterday',
          utterances: [
            Utterance(
              start: Duration.zero,
              end: Duration(seconds: 6),
              speaker: 1,
              text: '记得跟进合同的用印进度。',
            ),
          ],
        ),
      );

    await _pumpWithRouter(tester, backend);
    await tester.enterText(find.byKey(const Key('search-field')), '合同');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    // 两个天组头（最新在前）。
    final todayHeader = DateFormat.MMMEd('zh').format(today);
    final yesterdayHeader = DateFormat.MMMEd('zh').format(yesterday);
    expect(find.text(todayHeader), findsOneWidget);
    expect(find.text(yesterdayHeader), findsOneWidget);
    expect(
      tester.getTopLeft(find.text(todayHeader)).dy,
      lessThan(tester.getTopLeft(find.text(yesterdayHeader)).dy),
    );

    // 片段卡片：标题 + 「N 处命中」。
    expect(find.text('商务合同评审'), findsOneWidget);
    expect(find.text('3 处命中'), findsOneWidget);
    expect(find.text('合同签署提醒'), findsOneWidget);
    expect(find.text('1 处命中'), findsOneWidget);

    // 预览只显示片段内前 2 句命中。
    expect(find.textContaining('付款条款', findRichText: true), findsOneWidget);
    expect(find.textContaining('违约责任', findRichText: true), findsOneWidget);
    expect(find.textContaining('归档', findRichText: true), findsNothing);

    // 展开后显示全部 3 处命中，可收起。
    await tester.tap(find.text('展开全部 3 处命中'));
    await tester.pumpAndSettle();
    expect(find.textContaining('归档', findRichText: true), findsOneWidget);
    expect(find.text('收起'), findsOneWidget);
  });

  testWidgets('点击结果进入片段详情并定位到句子', (tester) async {
    final backend = await onboardedBackend();
    await _pumpWithRouter(tester, backend);

    await tester.enterText(find.byKey(const Key('search-field')), '术语表');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    // 点击结果行：RichText 不可直接命中，用其下方的时间戳行定位父级 InkWell。
    await tester.tap(find.text('10:30').first);
    await tester.pumpAndSettle();

    // 已进入片段详情。
    expect(find.text('片段详情'), findsOneWidget);
    expect(find.text('记得把术语表里的 sherpa-onnx 修正一下。'), findsOneWidget);
  });

  /// 播种一段今天 09:00 的 confirmed 片段（含两处「合同」命中句）。
  void seedContractClip(DemoBackend backend) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    backend.recordings.put(
      Recording(
        id: 'hl-1',
        startedAt: today.add(const Duration(hours: 9)),
        duration: const Duration(minutes: 2),
        status: ProcessingStatus.completed,
        rawPath: '/demo/hl-1.wav',
        triage: TriageStatus.confirmed,
        title: '商务合同评审',
      ),
    );
    backend.transcripts.put(
      const Transcript(
        recordingId: 'hl-1',
        utterances: [
          Utterance(
            start: Duration.zero,
            end: Duration(seconds: 8),
            speaker: 1,
            text: '先过一遍合同的付款条款。',
          ),
        ],
      ),
    );
  }

  testWidgets('清空输入后回到空态建议 chips（输入→结果→清空的最后一环）', (tester) async {
    final backend = await onboardedBackend();
    seedContractClip(backend);
    await _pumpWithRouter(tester, backend);

    await tester.enterText(find.byKey(const Key('search-field')), '合同');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('试一试：'), findsNothing); // 前置：已在结果态
    expect(find.text('商务合同评审'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('search-field')), '');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(find.text('试一试：'), findsOneWidget);
    expect(find.textContaining('处命中'), findsNothing);
  });

  testWidgets('命中词高亮：独立加粗 span（RichText 样式断言）', (tester) async {
    final backend = await onboardedBackend();
    seedContractClip(backend);
    await _pumpWithRouter(tester, backend);

    await tester.enterText(find.byKey(const Key('search-field')), '合同');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    // 遍历 RichText，断言「合同」子串是独立 span 且加粗。
    var foundBold = false;
    for (final element in find.byType(RichText).evaluate()) {
      final rich = element.widget as RichText;
      final span = rich.text as TextSpan;
      final children = span.children ?? const <InlineSpan>[];
      for (final child in children) {
        if (child is TextSpan && child.text != null && child.text!.contains('合同')) {
          if (child.style?.fontWeight == FontWeight.bold ||
              child.style?.fontWeight == FontWeight.w700) {
            foundBold = true;
          }
        }
      }
    }
    expect(foundBold, isTrue, reason: '命中词应渲染为加粗的独立 TextSpan');
  });

  testWidgets('结果超过一页时给「加载更多」，拉完给「没有更多结果」', (tester) async {
    final backend = await onboardedBackend();
    // 一段今天 09:00 的片段，60 句都含「锚点句子」（一页 50 条，需翻一页）。
    final now = DateTime.now();
    backend.recordings.put(
      Recording(
        id: 'pg-1',
        startedAt: DateTime(now.year, now.month, now.day).add(const Duration(hours: 9)),
        duration: const Duration(minutes: 30),
        status: ProcessingStatus.completed,
        rawPath: '/demo/pg-1.wav',
        title: '分页探测片段',
      ),
    );
    backend.transcripts.put(
      Transcript(
        recordingId: 'pg-1',
        utterances: [
          for (var i = 1; i <= 60; i++)
            Utterance(
              start: Duration(seconds: i),
              end: Duration(seconds: i + 1),
              text: '锚点句子第 $i 句',
            ),
        ],
      ),
    );

    await _pumpWithRouter(tester, backend);
    await tester.enterText(find.byKey(const Key('search-field')), '锚点句子');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    // 第一页：50 处命中，底部有「加载更多」。
    expect(find.text('50 处命中'), findsOneWidget);
    expect(find.text('加载更多'), findsOneWidget);

    await tester.tap(find.byKey(const Key('search-load-more')));
    await tester.pumpAndSettle();

    // 第二页拉完：命中数补齐到 60，翻页按钮换成「没有更多结果」。
    expect(find.text('60 处命中'), findsOneWidget);
    expect(find.text('加载更多'), findsNothing);
    expect(find.text('没有更多结果了'), findsOneWidget);
  });

  testWidgets('「包含最近删除」开关：默认搜不到，打开后能找到', (tester) async {
    final backend = await onboardedBackend();
    // 一段已进「最近删除」的片段（trashedAt 落库）。
    final now = DateTime.now();
    backend.recordings.put(
      Recording(
        id: 'tr-1',
        startedAt: DateTime(now.year, now.month, now.day).add(const Duration(hours: 10)),
        duration: const Duration(minutes: 2),
        status: ProcessingStatus.completed,
        rawPath: '/demo/tr-1.wav',
        triage: TriageStatus.rejected,
        trashedAt: now.subtract(const Duration(hours: 1)),
        title: '刚删的探测片段',
      ),
    );
    backend.transcripts.put(
      const Transcript(
        recordingId: 'tr-1',
        utterances: [
          Utterance(start: Duration.zero, end: Duration(seconds: 5), text: '删除探测词就在这句里。'),
        ],
      ),
    );

    await _pumpWithRouter(tester, backend);
    await tester.enterText(find.byKey(const Key('search-field')), '删除探测词');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    // 默认不含最近删除：空态。
    expect(find.text('没有找到相关内容'), findsOneWidget);

    // 打开开关：同一段内容能搜到。
    await tester.tap(find.byKey(const Key('search-include-trashed')));
    await tester.pumpAndSettle();
    expect(find.text('没有找到相关内容'), findsNothing);
    expect(find.text('刚删的探测片段'), findsOneWidget);
    expect(find.text('1 处命中'), findsOneWidget);

    // 关回开关：恢复空态。
    await tester.tap(find.byKey(const Key('search-include-trashed')));
    await tester.pumpAndSettle();
    expect(find.text('没有找到相关内容'), findsOneWidget);
  });

  testWidgets('textScaler 2.0 不溢出', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(800, 1200));
    await tester.pumpWidget(
      ProviderScope(
        overrides: backend.overrides,
        child: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const SearchPage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
