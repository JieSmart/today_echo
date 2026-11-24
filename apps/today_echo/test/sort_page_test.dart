/// 「归置」页（环 6 起 Prism 行式列表）与 ClipCard 按钮接线测试：
/// 最近删除的恢复/彻底删除按钮、SegmentedControl Tab 行（标签带计数）、
/// 三分类流转（疑似确认/恢复/彻底删除二次确认）、最新在前排序、
/// textScaler 2.0 不溢出；今日片段卡的三分类按钮（确认/判非正事/反悔）
/// 到 TriageActions 的绑定。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/services/triage_service.dart';
import 'package:today_echo/ui/demo/demo.dart';
import 'package:today_echo/ui/pages/segment/segment_detail_page.dart';
import 'package:today_echo/ui/pages/sort/sort_page.dart';
import 'package:today_echo/ui/pages/today/today_page.dart';

import 'helpers.dart';

void _tallWindow(WidgetTester tester) => setWindowSize(tester, const Size(1000, 2400));

/// 切到「最近删除」tab（种子数据 trash=1 时标签带计数「最近删除 1」）。
Future<void> _openTrashTab(WidgetTester tester) async {
  await tester.tap(find.text('最近删除 1'));
  await tester.pumpAndSettle();
}

void main() {
  group('SortPage 最近删除接线', () {
    testWidgets('recover-clip 点击后片段回到待确认', (tester) async {
      _tallWindow(tester);
      final backend = DemoBackend();
      await pumpPage(tester, const SortPage(), backend.overrides);

      // 切到「最近删除」tab（SegmentedControl 标签带计数）。
      await _openTrashTab(tester);

      // 种子数据里有一段最近删除（标题「茶水间闲聊（判定：不是正事）」类）。
      final recover = find.byKey(const Key('recover-clip'));
      expect(recover, findsOneWidget);
      await tester.tap(recover);
      await tester.pumpAndSettle();

      // 恢复后：最近删除里不再有可恢复片段（或数量减少），且不抛错。
      final trashed = await backend.recordings.byTriage({TriageStatus.rejected});
      expect(trashed, isEmpty);
      final pending = await backend.recordings.byTriage({TriageStatus.pending});
      expect(pending, isNotEmpty);
    });

    testWidgets('purge-clip 点击后片段被彻底删除（数据库记录消失）', (tester) async {
      _tallWindow(tester);
      final backend = DemoBackend();
      await pumpPage(tester, const SortPage(), backend.overrides);

      await _openTrashTab(tester);

      final before = await backend.recordings.byTriage({TriageStatus.rejected});
      expect(before, hasLength(1));

      await tester.tap(find.byKey(const Key('purge-clip')));
      await tester.pumpAndSettle();
      // 彻底删除不可恢复：先确认再删，点确认按钮才真正删除。
      await tester.tap(find.byKey(const Key('confirm-purge')));
      await tester.pumpAndSettle();

      // 彻底删除：记录与最近删除都清空。
      expect(await backend.recordings.byId(before.single.id), isNull);
      expect(await backend.recordings.byTriage({TriageStatus.rejected}), isEmpty);
    });

    testWidgets('倒计时文案展示剩余天数', (tester) async {
      _tallWindow(tester);
      final backend = DemoBackend();
      await pumpPage(tester, const SortPage(), backend.overrides);

      await _openTrashTab(tester);

      // 种子：2 天前进的最近删除、保留 30 天 → 剩 28 天。
      expect(find.textContaining('28'), findsWidgets);
    });

    testWidgets('查看/收起文字稿：展开显示说话人行，再点收起', (tester) async {
      _tallWindow(tester);
      final backend = DemoBackend();
      await pumpPage(tester, const SortPage(), backend.overrides);

      await _openTrashTab(tester);

      // 折叠态：只显示首句预览（「中午吃什么？」），第二句不显示。
      expect(find.text('楼下新开了家面馆，要不要去试试。'), findsNothing);

      await tester.tap(find.text('查看文字稿'));
      await tester.pumpAndSettle();
      // 展开：说话人标签与文本分行（与 ClipCard 展开行同构）。
      expect(find.text('说话人 1'), findsOneWidget);
      expect(find.text('中午吃什么？'), findsWidgets);
      expect(find.text('楼下新开了家面馆，要不要去试试。'), findsOneWidget);
      // 按钮翻转为「收起文字稿」。
      expect(find.text('收起文字稿'), findsOneWidget);
      expect(find.text('查看文字稿'), findsNothing);

      await tester.tap(find.text('收起文字稿'));
      await tester.pumpAndSettle();
      expect(find.text('楼下新开了家面馆，要不要去试试。'), findsNothing);
      expect(find.text('查看文字稿'), findsOneWidget);
    });

    testWidgets('tab 计数徽标：种子 pending=1、trash=1；清空后归零隐藏', (tester) async {
      _tallWindow(tester);
      final backend = DemoBackend();
      await pumpPage(tester, const SortPage(), backend.overrides);

      // 两个 tab 标签各带计数 1（SegmentedControl 标签拼计数）。
      expect(find.text('待确认 1'), findsOneWidget);
      expect(find.text('最近删除 1'), findsOneWidget);

      // 恢复唯一的 rejected 片段 → 最近删除计数消失。
      await _openTrashTab(tester);
      await tester.tap(find.byKey(const Key('recover-clip')));
      await tester.pumpAndSettle();
      // 此刻只有 pending tab 有计数（种子 1 + 恢复回来的 1 = 2），trash 计数消失。
      expect(find.text('最近删除 1'), findsNothing);
      expect(find.text('待确认 2'), findsOneWidget);
    });

    testWidgets('待确认列表最新在前：较晚开始的片段排在上面（降序）', (tester) async {
      _tallWindow(tester);
      final backend = DemoBackend();
      // 种子里已有一段 40 天前的 pending（「客户访谈」）；再铺两段同一天
      // 不同时刻的 pending，验证列表按开始时间降序——最新的排最前，
      // 最旧的种子片段垫底。
      final base = DateTime.now();
      final day = DateTime(base.year, base.month, base.day - 5);
      Recording pendingClip(String id, DateTime at, String title) => Recording(
        id: id,
        startedAt: at,
        duration: const Duration(minutes: 2),
        status: ProcessingStatus.completed,
        rawPath: '/demo/$id.wav',
        triage: TriageStatus.pending,
        title: title,
      );
      backend.recordings.put(
        pendingClip('sort-older', day.add(const Duration(hours: 8)), '较早的待确认片段'),
      );
      backend.recordings.put(
        pendingClip('sort-newer', day.add(const Duration(hours: 20)), '较晚的待确认片段'),
      );
      await pumpPage(tester, const SortPage(), backend.overrides);

      final newerTop = tester.getTopLeft(find.text('较晚的待确认片段')).dy;
      final olderTop = tester.getTopLeft(find.text('较早的待确认片段')).dy;
      final seedTop = tester.getTopLeft(find.text('客户访谈 · 数字人展厅需求')).dy;
      expect(newerTop < olderTop, isTrue, reason: '较晚开始的片段应排在较早日上面');
      expect(olderTop < seedTop, isTrue, reason: '种子片段在 40 天前，应排在最后');
    });

    testWidgets('两个 tab 的空态文案', (tester) async {
      _tallWindow(tester);
      final backend = DemoBackend();
      // 清掉全部种子片段 → 两 tab 都空（SegmentedControl 标签不带计数）。
      final all = await backend.recordings.all();
      for (final r in all) {
        await backend.recordings.delete(r.id);
      }
      await pumpPage(tester, const SortPage(), backend.overrides);

      expect(find.text('没有待确认的片段了'), findsOneWidget);

      await tester.tap(find.text('最近删除'));
      await tester.pumpAndSettle();
      expect(find.text('最近删除是空的'), findsOneWidget);
    });

    testWidgets('textScaler 2.0（PrismApp 钳制 1.6）下两列表不溢出（宽 1000 与窄 600 各一遍）', (tester) async {
      final backend = DemoBackend();
      // 口径与 adaptive_test 一致：PrismApp 的 _TextScale 读
      // platformDispatcher.textScaleFactor（不读继承的 MediaQuery——外层
      // 包 textScaler 会被 _TextScaler 覆盖成假绿），pumpPage 的 PrismApp
      // 与 app.dart 同配 min/max 0.85/1.6——系统 2.0 输入实际渲染 1.6。
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final size in const [Size(1000, 2400), Size(600, 2400)]) {
        setWindowSize(tester, size);
        await pumpPage(tester, const SortPage(), backend.overrides);
        expect(tester.takeException(), isNull, reason: '待确认列表 $size 溢出');

        await tester.tap(find.text('最近删除 1'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '最近删除列表 $size 溢出');
      }
    });

    testWidgets('待确认行展开区行内播放条：存在、可播放、不跳详情页', (tester) async {
      _tallWindow(tester);
      final players = <DemoAudioPlayback>[];
      final backend = DemoBackend(
        audioFactory: () {
          final player = DemoAudioPlayback();
          players.add(player);
          return player;
        },
      );
      await pumpPage(tester, const SortPage(), backend.overrides);

      // 展开种子待确认片段（客户访谈 · 数字人展厅需求，时长 5 分钟）。
      await tester.tap(find.text('客户访谈 · 数字人展厅需求'));
      await tester.pumpAndSettle();

      // 播放条存在：播放/暂停键 + 等宽「进度 / 总时间」。
      expect(find.byKey(const Key('pending-play-toggle')), findsOneWidget);
      expect(find.text('0:00 / 5:00'), findsOneWidget);
      // 「回放」进详情页按钮已移除（就地播放为主，2026-10-23 用户走查）。
      expect(find.text('回放'), findsNothing);

      // 点播放：就地装载降噪音频并播放，不跳详情页。
      await tester.tap(find.byKey(const Key('pending-play-toggle')));
      // 播放起周期计时器，不能 pumpAndSettle。
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(SegmentDetailPage), findsNothing);
      expect(players, hasLength(1));
      expect(players.single.lastLoadedPath, '/demo/demo-20251122-150000-000.denoised.wav');
      expect(players.single.lastSeekedTo, Duration.zero);
      // 播放中：键翻转为暂停。
      expect(find.byTooltip('暂停'), findsOneWidget);
    });
  });

  group('TodayPage ClipCard 三分类按钮接线', () {
    DemoBackend? backendForSeeding;

    /// 今日页的按钮只对「今天」的片段出现；种子数据里今天 4 段全是
    /// processing 系（无 pending/confirmed），所以先注入一段今天的
    /// pending / confirmed 片段再点按钮。
    Recording todayRec(String id, TriageStatus triage) {
      // 锚定今天上午：now-1h 在 00:00–01:00 之间会落到昨天，今日页按
      // 自然日过滤就整卡消失（2026-11-11 门禁实测）。
      final now = DateTime.now();
      final rec = Recording(
        id: id,
        startedAt: DateTime(now.year, now.month, now.day, 9),
        duration: const Duration(minutes: 2),
        status: ProcessingStatus.completed,
        rawPath: '/demo/$id.wav',
        triage: triage,
        title: '接线测试片段',
      );
      // 动作按钮在文字稿区域内渲染：没有文字稿的卡展开后只显示「暂无文字稿」。
      final transcripts = backendForSeeding!.transcripts;
      transcripts.put(
        Transcript(
          recordingId: id,
          utterances: const [
            Utterance(
              start: Duration.zero,
              end: Duration(seconds: 4),
              text: '这是一段接线测试用文字稿',
              speaker: 1,
            ),
          ],
        ),
      );
      return rec;
    }

    /// 展开片段卡（ClipCard 折叠态不显示动作按钮），返回是否成功。
    Future<void> expandCard(WidgetTester tester, String id) async {
      await tester.tap(find.text('接线测试片段'));
      await tester.pumpAndSettle();
    }

    testWidgets('待确认片段卡：confirm-clip 点击后进入已确认', (tester) async {
      _tallWindow(tester);
      final backend = DemoBackend();
      backendForSeeding = backend;
      backend.recordings.put(todayRec('wire-pending', TriageStatus.pending));
      await pumpPage(tester, const TodayPage(), backend.overrides);
      await expandCard(tester, 'wire-pending');

      final confirm = find.byKey(const Key('confirm-clip'));
      expect(confirm, findsOneWidget);
      await tester.tap(confirm);
      await tester.pumpAndSettle();

      final confirmed = await backend.recordings.byId('wire-pending');
      expect(confirmed!.triage, TriageStatus.confirmed);
    });

    testWidgets('已确认片段卡：unconfirm-clip 点击后回到待确认', (tester) async {
      _tallWindow(tester);
      final backend = DemoBackend();
      backendForSeeding = backend;
      backend.recordings.put(todayRec('wire-confirmed', TriageStatus.confirmed));
      await pumpPage(tester, const TodayPage(), backend.overrides);
      await expandCard(tester, 'wire-confirmed');

      final unconfirm = find.byKey(const Key('unconfirm-clip'));
      expect(unconfirm, findsOneWidget);
      await tester.tap(unconfirm);
      await tester.pumpAndSettle();

      final pending = await backend.recordings.byId('wire-confirmed');
      expect(pending!.triage, TriageStatus.pending);
    });

    testWidgets('待确认片段卡：reject-clip 点击后进入最近删除', (tester) async {
      _tallWindow(tester);
      final backend = DemoBackend();
      backendForSeeding = backend;
      backend.recordings.put(todayRec('wire-reject', TriageStatus.pending));
      await pumpPage(tester, const TodayPage(), backend.overrides);
      await expandCard(tester, 'wire-reject');

      final reject = find.byKey(const Key('reject-clip'));
      expect(reject, findsOneWidget);
      await tester.tap(reject);
      // 拒绝后时间线过滤掉 rejected 片段；状态卡波形动画会一直跳帧，
      // pumpAndSettle 收不住，改用固定时长 pump。
      await tester.pump(const Duration(milliseconds: 300));

      final trashed = await backend.recordings.byId('wire-reject');
      expect(trashed!.triage, TriageStatus.rejected);
      expect(trashed.trashedAt, isNotNull);
      expect(trashed.trashRetentionDays, defaultTrashRetentionDays);
    });

    testWidgets('已确认片段卡：reject-confirmed-clip 直接判非正事进最近删除', (tester) async {
      _tallWindow(tester);
      final backend = DemoBackend();
      backendForSeeding = backend;
      backend.recordings.put(todayRec('wire-reject2', TriageStatus.confirmed));
      await pumpPage(tester, const TodayPage(), backend.overrides);
      await expandCard(tester, 'wire-reject2');

      final reject = find.byKey(const Key('reject-confirmed-clip'));
      expect(reject, findsOneWidget);
      await tester.tap(reject);
      await tester.pump(const Duration(milliseconds: 300));

      final trashed = await backend.recordings.byId('wire-reject2');
      expect(trashed!.triage, TriageStatus.rejected);
      expect(trashed.trashedAt, isNotNull, reason: '进最近删除必须写 trashedAt');
      expect(trashed.trashRetentionDays, defaultTrashRetentionDays);
    });
  });
}
