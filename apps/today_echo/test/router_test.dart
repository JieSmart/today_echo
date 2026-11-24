/// 导航状态测试（TECH §2.2.1 / §6.1）：URL 路由退役后——
/// Tab 切换由 `currentTabIndexProvider` 驱动（壳层 IndexedStack 容器），
/// 子页走 `Navigator.push(CardPageRoute)` 栈；`?t=` 定位参数改为
/// `SegmentDetailPage(recordingId:, initialSeek:)` 构造参数直传
/// （TECH §2.2.3，M10：本机应用无 URL/深链）。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/ui/pages/search/search_page.dart';
import 'package:today_echo/ui/pages/segment/segment_detail_page.dart';
import 'package:today_echo/ui/pages/settings/settings_page.dart';
import 'package:today_echo/ui/pages/sort/sort_page.dart';
import 'package:today_echo/ui/pages/summary/summary_page.dart';
import 'package:today_echo/ui/pages/today/today_page.dart';
import 'package:today_echo/ui/providers/nav_providers.dart';
import 'package:today_echo/ui/providers/ui_prefs_provider.dart';

import 'helpers.dart';

void main() {
  testWidgets('壳层 Tab 切换：4 Tab 可点击切换（侧栏；设置走弹窗分流）', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(1200, 900));
    await pumpApp(tester, backend);

    // 默认今天。IndexedStack 下未选中页 offstage，find.byType 默认跳过。
    expect(find.byType(TodayPage), findsOneWidget);

    // 侧栏目的地行（锁 ref 库内 ValueKey(destination.label)）。
    Future<void> switchTab(String label, Type pageType) async {
      await tester.tap(find.byKey(ValueKey(label)));
      await tester.pumpAndSettle();
      expect(find.byType(pageType), findsOneWidget, reason: 'Tab「$label」应切换到对应页面');
    }

    await switchTab('归置', SortPage);
    await switchTab('总结', SummaryPage);
    await switchTab('搜索', SearchPage);
    await switchTab('今天', TodayPage);
    // 桌面 macOS「设置」走侧栏左下角入口弹窗分流（不切 Tab），见 adaptive_test。
    await tester.tap(find.byKey(const Key('sidebar-settings')));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsNothing);
    expect(find.byKey(const Key('settings-dialog-content')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('壳层 Tab 切换：窄屏 dock 同样可切换 5 Tab', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(600, 900));
    await pumpApp(tester, backend);

    expect(find.byType(TodayPage), findsOneWidget);

    Future<void> switchTab(String label, Type pageType) async {
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
      expect(find.byType(pageType), findsOneWidget, reason: 'dock「$label」应切换到对应页面');
    }

    await switchTab('归置', SortPage);
    await switchTab('总结', SummaryPage);
    await switchTab('搜索', SearchPage);
    await switchTab('设置', SettingsPage);
    await switchTab('今天', TodayPage);
    expect(tester.takeException(), isNull);
  });

  testWidgets('子页 push/pop：今日片段进详情（CardPageRoute）再返回', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(1200, 900));
    await pumpApp(tester, backend);

    // 时间轴片段卡的回放按钮（demo 种子 rec1Id）。
    await tester.tap(find.byKey(const Key('play-demo-20260101-090000-000')));
    await tester.pumpAndSettle();
    expect(find.byType(SegmentDetailPage), findsOneWidget);

    // 返回主壳（pop CardPageRoute；详情页 AppBar 无系统返回键）。
    Navigator.of(tester.element(find.byType(SegmentDetailPage))).pop();
    await tester.pumpAndSettle();
    expect(find.byType(SegmentDetailPage), findsNothing);
    expect(find.byType(TodayPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('?t= 语义：initialSeek 构造参数直传（>0 自动定位播放，不崩溃）', (tester) async {
    final backend = await onboardedBackend();
    // 带定位跳入会自动播放（demo 播放器起 100ms 周期计时器），
    // 不能 pumpAndSettle，改固定帧推进。
    await pumpPageNoSettle(
      tester,
      SegmentDetailPage(
        recordingId: 'demo-20260101-090000-000',
        initialSeek: const Duration(milliseconds: 12500),
      ),
      backend.overrides,
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull, reason: 'initialSeek 直传应正常进入定位播放');

    await backend.recorder.dispose();
    await tester.pump();
  });

  testWidgets('initialSeek 缺失（Duration.zero）同样可渲染', (tester) async {
    final backend = await onboardedBackend();
    await pumpPage(
      tester,
      SegmentDetailPage(recordingId: 'demo-20260101-090000-000'),
      backend.overrides,
    );
    expect(find.byType(SegmentDetailPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('今天页「总结」入口切总结 Tab（P2-2 回归：不再 push 独立实例）', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(1200, 900));
    await pumpApp(tester, backend);

    await tester.tap(find.byKey(const Key('summary-today')));
    await tester.pumpAndSettle();

    // 导航状态切到 summary；SummaryPage 只有 Tab 内一个实例（不是推入的
    // 独立路由——否则页内「去归置/返回今天」切 Tab 会看不见变化）。
    final container = ProviderScope.containerOf(tester.element(find.byType(SummaryPage)));
    expect(container.read(currentTabIndexProvider), BranchIndex.summary);
    expect(find.byType(SummaryPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('总结 Tab 待确认态「去归置」切 Tab 生效（P2-2 回归）', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(1200, 900));
    // 清掉种子（含当天总结与 confirmed 片段），播种当天 1 段 pending →
    // 待确认态（_PendingNeedsDecision）。
    for (final r in await backend.recordings.all()) {
      await backend.recordings.delete(r.id);
    }
    backend.summaries.debugClear();
    final base = DateTime.now();
    backend.recordings.put(
      Recording(
        id: 'sum-pending-only',
        startedAt: DateTime(base.year, base.month, base.day, 9),
        duration: const Duration(minutes: 2),
        status: ProcessingStatus.completed,
        rawPath: '/demo/sum-pending-only.wav',
        triage: TriageStatus.pending,
        title: '待确认片段',
      ),
    );
    await pumpApp(tester, backend);

    await tester.tap(find.byKey(const ValueKey('总结')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('go-sort-from-summary')), findsOneWidget);

    await tester.tap(find.byKey(const Key('go-sort-from-summary')));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(tester.element(find.byType(SortPage).first));
    expect(container.read(currentTabIndexProvider), BranchIndex.sort);
    expect(tester.takeException(), isNull);
  });

  testWidgets('总结 Tab 空态「返回今天」切 Tab 生效（P2-2 回归）', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(1200, 900));
    // 清空片段与总结 → 空态（_EmptyBody）。
    for (final r in await backend.recordings.all()) {
      await backend.recordings.delete(r.id);
    }
    backend.summaries.debugClear();
    await pumpApp(tester, backend);

    await tester.tap(find.byKey(const ValueKey('总结')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('back-to-today')), findsOneWidget);

    await tester.tap(find.byKey(const Key('back-to-today')));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(tester.element(find.byType(TodayPage).first));
    expect(container.read(currentTabIndexProvider), BranchIndex.today);
    expect(tester.takeException(), isNull);
  });
}
