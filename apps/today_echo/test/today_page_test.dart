/// 「今日」页测试：时间轴（ClipCard）排序、过滤胶囊、磁盘暂停横幅、
/// 「总结今天（N 段）」按钮、正在录制的 LiveClip、空态与日期切换。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import 'package:today_echo/services/triage_service.dart' show triageRetryExhaustedNote;
import 'package:today_echo/ui/demo/demo.dart';
import 'package:today_echo/ui/pages/segment/segment_detail_page.dart';
import 'package:today_echo/ui/pages/today/today_page.dart';
import 'package:today_echo/ui/providers/providers.dart';
import 'package:today_echo/ui/widgets/speaker_timeline.dart';

import 'helpers.dart';

Future<void> _pump(WidgetTester tester, DemoBackend backend) =>
    pumpPage(tester, const TodayPage(), backend.overrides);

/// 加高窗口：整页内容一次排开，避免滚动查找。
void _tallWindow(WidgetTester tester) => setWindowSize(tester, const Size(1000, 2400));

/// 锚定「今天」的确定时刻。用 now-时长播种会在午夜前后（00:00–02:00）落到
/// 昨天，今日页按自然日过滤就整卡消失，用例随墙上时钟时绿时红（2026-11-11
/// 门禁实测）。今日页不区分时刻，锚到上午即可。
DateTime _todayAt(int hour) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day, hour);
}

Recording _rec(
  String id,
  DateTime day, {
  required int hour,
  TriageStatus triage = TriageStatus.processing,
  String? title,
  ProcessingStatus status = ProcessingStatus.completed,
  String? error,
}) => Recording(
  id: id,
  startedAt: day.add(Duration(hours: hour)),
  duration: const Duration(minutes: 2),
  status: status,
  rawPath: '/demo/$id.wav',
  triage: triage,
  title: title,
  error: error,
);

/// 时间线仓储替身：只控制两条 watch 流，其余方法返回空，避免碰真实数据库。
final class _StubRecordings implements RecordingRepository {
  _StubRecordings({this.dayStream, this.failDay = false});

  final Stream<List<Recording>>? dayStream;
  final bool failDay;

  @override
  Stream<List<Recording>> watchDay(DateTime day) =>
      failDay ? Stream<List<Recording>>.error(StateError('db corrupted')) : dayStream!;

  @override
  Stream<List<Recording>> watchTriage(Set<TriageStatus> statuses) => const Stream.empty();

  @override
  Future<void> upsert(Recording recording) async {}
  @override
  Future<Recording?> byId(String id) async => null;
  @override
  Future<List<Recording>> byDay(DateTime day) async => const [];
  @override
  Future<List<Recording>> pending() async => const [];
  @override
  Future<List<Recording>> all() async => const [];
  @override
  Future<Set<DateTime>> recordedDaysOfMonth(int year, int month) async => const {};
  @override
  Future<List<Recording>> byTriage(Set<TriageStatus> statuses) async => const [];
  @override
  Future<List<Recording>> expiredTrash() async => const [];
  @override
  Future<void> delete(String id) async {}
}

List<Override> _replaceRecordingRepo(DemoBackend backend, RecordingRepository repo) => [
  recordingRepositoryProvider.overrideWithValue(repo),
  ...backend.overrides.where((o) => !o.toString().contains('RecordingRepository')),
];

void main() {
  testWidgets('宽屏单列骨架：不再有左 380 状态栏，内容限宽 ~720 居中', (tester) async {
    setWindowSize(tester, const Size(1200, 2400));
    final backend = DemoBackend();
    await _pump(tester, backend);

    // 结构断言：宽屏不再有「左 380 固定宽状态栏 + 右时间轴」双栏版式。
    expect(find.byWidgetPredicate((w) => w is SizedBox && w.width == 380), findsNothing);
    // 内容区限宽 720（原型内容区 max-width ~720 视觉居中）。
    expect(
      find.byWidgetPredicate((w) => w is ConstrainedBox && w.constraints.maxWidth == 720),
      findsOneWidget,
    );
    // 页头一行：衬线日期 + 状态胶囊 + 总结按钮同页可见。
    expect(find.textContaining('月'), findsWidgets);
    expect(find.byKey(const Key('summary-today')), findsOneWidget);
    // 用户报障回归（页头日期黄色双下划线）：日期是裸手写衬线 TextStyle，
    // 原先继承 PrismApp 的 WidgetsApp 诊断 fallback（红字 + 黄双下划线）。
    // 测试壳 builder 与 app.dart 同构、已用主题 body 覆盖默认文本样式，
    // 渲染出的样式须无下划线。
    final now = DateTime.now();
    final dateStyle = tester
        .renderObject<RenderParagraph>(find.text('${now.month}月${now.day}日'))
        .text
        .style;
    expect(dateStyle?.decoration, TextDecoration.none, reason: '页头日期不得继承诊断 fallback 的黄双下划线');
    expect(dateStyle?.decorationStyle, isNull);
  });

  testWidgets('时间轴：默认最近在前（倒序），点排序胶囊切回正序', (tester) async {
    _tallWindow(tester);
    final backend = DemoBackend();
    await _pump(tester, backend);

    // ClipCard 头部的时间区间（mono，`HH:mm – HH:mm`）。
    expect(find.textContaining('09:00 – 09:03'), findsOneWidget);
    expect(find.textContaining('10:30 – 10:31'), findsOneWidget);
    expect(find.textContaining('14:00 – 14:00'), findsOneWidget);
    expect(find.textContaining('16:00 – 16:02'), findsOneWidget);

    double topOf(String s) => tester.getTopLeft(find.textContaining(s)).dy;

    // 默认「最近在前」：16:00 卡在 10:30 卡上方，胶囊文案为「最近在前」。
    expect(topOf('16:00 – 16:02'), lessThan(topOf('10:30 – 10:31')));
    expect(find.text('最近在前'), findsOneWidget);

    // 点排序胶囊 → 「最早在前」，恢复升序（09:00 卡在 10:30 卡上方）。
    await tester.tap(find.byKey(const Key('toggle-order')));
    await tester.pumpAndSettle();
    expect(find.text('最早在前'), findsOneWidget);
    expect(topOf('09:00 – 09:03'), lessThan(topOf('10:30 – 10:31')));
  });

  testWidgets('进度带点选：卡内就地播放，不跳页', (tester) async {
    _tallWindow(tester);
    final players = <DemoAudioPlayback>[];
    final backend = DemoBackend(
      audioFactory: () {
        final player = DemoAudioPlayback();
        players.add(player);
        return player;
      },
    );
    await _pump(tester, backend);

    // 展开 09:00 的卡片（demo 当天唯一有文字稿的片段）。
    await tester.tap(find.text('09:00 – 09:03'));
    await tester.pumpAndSettle();

    // 播放键常驻最前（未播过也在），键旁等宽「进度 / 总时间」。
    expect(find.byKey(const Key('card-play-toggle')), findsOneWidget);
    expect(find.text('0:00 / 3:12'), findsOneWidget);

    // 点进度带中点。
    await tester.tap(find.byType(SpeakerTimeline));
    // 播放起周期计时器，不能 pumpAndSettle。
    await tester.pump(const Duration(milliseconds: 300));

    // 不跳页：仍在今天页，没有详情页。
    expect(find.byType(SegmentDetailPage), findsNothing);
    // 就地播：卡自己的播放器装载降噪音频、seek 到中点（总长 3:12 → 1:36）、
    // 播放中（卡内小键翻转为暂停）。
    expect(players, hasLength(1));
    expect(players.single.lastLoadedPath, '/demo/demo-20260101-090000-000.denoised.wav');
    expect(players.single.lastSeekedTo, const Duration(seconds: 96));
    expect(find.byTooltip('暂停'), findsOneWidget);
  });

  testWidgets('两张卡互斥：播第二张时第一张自动暂停', (tester) async {
    _tallWindow(tester);
    final players = <DemoAudioPlayback>[];
    final backend = DemoBackend(
      audioFactory: () {
        final player = DemoAudioPlayback();
        players.add(player);
        return player;
      },
    );
    final today = DateTime.now();
    final day = DateTime(today.year, today.month, today.day);
    backend.recordings
      ..put(_rec('dup-a', day, hour: 20, triage: TriageStatus.confirmed, title: '甲片段'))
      ..put(_rec('dup-b', day, hour: 21, triage: TriageStatus.confirmed, title: '乙片段'));
    backend.transcripts
      ..put(
        Transcript(
          recordingId: 'dup-a',
          utterances: const [
            Utterance(start: Duration.zero, end: Duration(seconds: 10), speaker: 1, text: '甲在说话。'),
          ],
        ),
      )
      ..put(
        Transcript(
          recordingId: 'dup-b',
          utterances: const [
            Utterance(start: Duration.zero, end: Duration(seconds: 10), speaker: 1, text: '乙在说话。'),
          ],
        ),
      );
    await _pump(tester, backend);

    // 默认最近在前：乙（21 点）在上。先播乙。
    await tester.tap(find.text('乙片段'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SpeakerTimeline).first);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byTooltip('暂停'), findsOneWidget);

    // 再展开甲（20 点，在下方）并点它的进度带 → 乙自动让位。
    await tester.tap(find.text('甲片段'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SpeakerTimeline).last);
    await tester.pump(const Duration(milliseconds: 300));

    expect(players, hasLength(2));
    expect(players[0].lastSeekedTo, const Duration(seconds: 60)); // 乙：2 分钟中点
    expect(players[1].lastSeekedTo, const Duration(seconds: 60)); // 甲：2 分钟中点
    // 同一时刻只有一张卡在播：页面上只有一枚「暂停」。
    expect(find.byTooltip('暂停'), findsOneWidget);
  });

  testWidgets('过滤胶囊：正事/待确认/最近删除只显示对应三分类的片段', (tester) async {
    _tallWindow(tester);
    final backend = DemoBackend();
    final today = DateTime.now();
    final day = DateTime(today.year, today.month, today.day);
    backend.recordings
      ..put(_rec('f-confirm', day, hour: 11, triage: TriageStatus.confirmed, title: '晨会纪要'))
      ..put(_rec('f-pending', day, hour: 12, triage: TriageStatus.pending, title: '闲聊片段'))
      ..put(_rec('f-trash', day, hour: 13, triage: TriageStatus.rejected, title: '噪音片段'));
    await _pump(tester, backend);

    // 「全部」：不含最近删除（判为不是正事的片段只在最近删除过滤里出现）。
    expect(find.text('晨会纪要'), findsOneWidget);
    expect(find.text('闲聊片段'), findsOneWidget);
    expect(find.text('噪音片段'), findsNothing);

    // 正事：只剩已确认段。
    await tester.tap(find.byKey(const Key('filter-ok')));
    await tester.pumpAndSettle();
    expect(find.text('晨会纪要'), findsOneWidget);
    expect(find.text('闲聊片段'), findsNothing);
    expect(find.text('噪音片段'), findsNothing);

    // 待确认。
    await tester.tap(find.byKey(const Key('filter-pending')));
    await tester.pumpAndSettle();
    expect(find.text('闲聊片段'), findsOneWidget);
    expect(find.text('晨会纪要'), findsNothing);

    // 最近删除。
    await tester.tap(find.byKey(const Key('filter-trash')));
    await tester.pumpAndSettle();
    expect(find.text('噪音片段'), findsOneWidget);
    expect(find.text('闲聊片段'), findsNothing);

    // 回到「全部」：最近删除仍不在。
    await tester.tap(find.byKey(const Key('filter-all')));
    await tester.pumpAndSettle();
    expect(find.text('晨会纪要'), findsOneWidget);
    expect(find.text('闲聊片段'), findsOneWidget);
    expect(find.text('噪音片段'), findsNothing);
  });

  testWidgets('磁盘暂停：横幅出现，「去调整阈值」按钮可点', (tester) async {
    _tallWindow(tester);
    final backend = DemoBackend();
    await _pump(tester, backend);

    backend.recorder.debugSetStatus(
      const RecorderStatus(phase: RecorderPhase.paused, pauseReason: '磁盘剩余空间不足'),
    );
    await tester.pumpAndSettle();

    expect(find.text('剩余空间不足，监听已暂停'), findsOneWidget);
    expect(find.text('已录内容不受影响，文字稿与音频都在。清理空间或调低阈值后会自动恢复监听。'), findsOneWidget);
    final button = find.byKey(const Key('go-settings'));
    expect(button, findsOneWidget);
    // 按钮可点：onPressed 已接（指向 /settings 的跳转）。
    expect(tester.widget<prism.OutlinedButton>(button).onPressed, isNotNull);
    // 状态胶囊切到「已暂停」。
    expect(find.text('已暂停'), findsWidgets);
  });

  testWidgets('总结按钮：无已确认段时只显示「总结今天」，确认后带段数', (tester) async {
    _tallWindow(tester);
    final backend = DemoBackend();
    // DemoBackend 种子数据含一段今天的 confirmed 片段；先清空再验证 0 段形态。
    for (final recording in await backend.recordings.all()) {
      await backend.recordings.delete(recording.id);
    }
    await _pump(tester, backend);

    expect(find.text('总结今天'), findsOneWidget);
    expect(find.textContaining('总结今天（'), findsNothing);

    final today = DateTime.now();
    final day = DateTime(today.year, today.month, today.day);
    backend.recordings.put(
      _rec('f-confirm-2', day, hour: 15, triage: TriageStatus.confirmed, title: '评审记录'),
    );
    await tester.pumpAndSettle();

    expect(find.text('总结今天（1 段）'), findsOneWidget);
  });

  testWidgets('正在录制：LiveClip 置顶（LiveBadge + 实时转写说明行）', (tester) async {
    _tallWindow(tester);
    final backend = DemoBackend();
    await _pump(tester, backend);

    backend.recorder.debugSetStatus(
      RecorderStatus(
        phase: RecorderPhase.recording,
        currentRecordingId: 'live-1',
        segmentStartedAt: DateTime.now(),
      ),
    );
    await tester.pumpAndSettle();

    // 蓝徽标（状态胶囊与 LiveBadge 同文案，至少出现一处）+ 说明行。
    expect(find.text('录制中 · 实时转写'), findsWidgets);
    expect(find.textContaining('连续 3 分钟无人说话'), findsOneWidget);

    // 收尾：回到 stopped 取消演示电平定时器与 LiveClip 计时，避免悬挂。
    backend.recorder.debugSetStatus(RecorderStatus.stopped);
    await tester.pumpAndSettle();
    expect(find.text('录制中 · 实时转写'), findsNothing);
  });

  testWidgets('日期切换到没有录音的一天显示空态', (tester) async {
    _tallWindow(tester);
    final backend = DemoBackend();
    await _pump(tester, backend);

    await tester.tap(find.byTooltip('前一天'));
    await tester.pumpAndSettle();
    expect(find.text('这一天还没有录音'), findsOneWidget);

    await tester.tap(find.byTooltip('后一天'));
    await tester.pumpAndSettle();
    expect(find.text('这一天还没有录音'), findsNothing);
  });

  testWidgets('录制中切到历史日期：实时元素隐藏（状态卡/胶囊），回今天恢复', (tester) async {
    _tallWindow(tester);
    final backend = DemoBackend();
    await _pump(tester, backend);

    backend.recorder.debugSetStatus(
      RecorderStatus(
        phase: RecorderPhase.recording,
        currentRecordingId: 'live-1',
        segmentStartedAt: DateTime.now(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('toggle-listening')), findsOneWidget); // 前置：今天显示状态卡

    await tester.tap(find.byTooltip('前一天'));
    await tester.pumpAndSettle();

    // 历史日期：监听状态卡与录制徽标都消失（录音在后台继续）。
    expect(find.byKey(const Key('toggle-listening')), findsNothing);
    expect(find.text('录制中 · 实时转写'), findsNothing);

    // 回到今天：实时元素恢复。
    await tester.tap(find.byTooltip('后一天'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('toggle-listening')), findsOneWidget);

    backend.recorder.debugSetStatus(RecorderStatus.stopped);
    await tester.pumpAndSettle();
  });

  testWidgets('待确认卡显示「重试中」徽标与失败附注（判定失败自动重试的唯一信号）', (tester) async {
    _tallWindow(tester);
    final backend = DemoBackend();
    backend.recordings.put(
      Recording(
        id: 'retry-1',
        startedAt: _todayAt(9),
        duration: const Duration(minutes: 1),
        status: ProcessingStatus.completed,
        rawPath: '/demo/retry-1.wav',
        triage: TriageStatus.pending,
        triageNote: '任务意义判定第 2 次请求失败，自动重试中 · 未定论前按「疑似」暂存',
        title: '判定重试中的片段',
      ),
    );
    // 附注行渲染在文字稿区域内：没有文字稿的卡只显示「暂无文字稿」。
    backend.transcripts.put(
      const Transcript(
        recordingId: 'retry-1',
        utterances: [
          Utterance(
            start: Duration.zero,
            end: Duration(seconds: 4),
            text: '判定重试测试用文字稿',
            speaker: 1,
          ),
        ],
      ),
    );
    // 重试徽标里的 spinner 是常驻动画，pumpAndSettle 收不住 → 用固定帧 pump。
    await pumpPageNoSettle(tester, const TodayPage(), backend.overrides);
    await tester.pump(const Duration(milliseconds: 100));

    // 卡头出现「重试中」徽标。
    expect(find.text('重试中'), findsOneWidget);

    // 展开后正文里有附注全文。
    await tester.tap(find.text('判定重试中的片段'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('自动重试中'), findsOneWidget);
  });

  testWidgets('重试达上限的附注显示「已暂停重试」而非「重试中」', (tester) async {
    _tallWindow(tester);
    final backend = DemoBackend();
    backend.recordings.put(
      Recording(
        id: 'retry-exhausted',
        startedAt: _todayAt(9),
        duration: const Duration(minutes: 1),
        status: ProcessingStatus.completed,
        rawPath: '/demo/retry-exhausted.wav',
        triage: TriageStatus.pending,
        triageNote: triageRetryExhaustedNote,
        title: '判定重试到上限的片段',
      ),
    );
    await pumpPageNoSettle(tester, const TodayPage(), backend.overrides);
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('已暂停重试'), findsOneWidget);
    expect(find.text('重试中'), findsNothing);
  });

  testWidgets('非重试语义的附注不显示重试徽标；无文字稿已完成片段标题显示附注而非「处理中」', (tester) async {
    _tallWindow(tester);
    final backend = DemoBackend();
    // 2026-10-19 第 3 轮走查 F1/F3：纯噪音片段（无标题、无文字稿、附注为
    // 「未获得文字稿…」）曾同时误示「处理中」标题与「重试中」转圈徽标。
    backend.recordings.put(
      Recording(
        id: 'no-transcript-1',
        startedAt: _todayAt(9),
        duration: const Duration(seconds: 13),
        status: ProcessingStatus.completed,
        rawPath: '/demo/no-transcript-1.wav',
        triage: TriageStatus.pending,
        triageNote: '未获得文字稿，无法自动判定，请人工确认',
      ),
    );
    await pumpPageNoSettle(tester, const TodayPage(), backend.overrides);
    await tester.pump(const Duration(milliseconds: 100));

    // 折叠卡标题位显示附注（本卡唯一会出现这段文字的地方）——
    // 若回退到「处理中」，这行就找不到。种子数据里其他处理中片段的
    // 「处理中」徽标属正常显示，不做全局排除断言。
    expect(find.textContaining('未获得文字稿'), findsOneWidget);
    // 非重试族附注不挂重试徽标。
    expect(find.text('重试中'), findsNothing);
    expect(find.text('已暂停重试'), findsNothing);
  });

  testWidgets('展开后再点卡片头部收起：转写行消失', (tester) async {
    _tallWindow(tester);
    final backend = DemoBackend();
    await _pump(tester, backend);

    // 09:00 的 confirmed 片段（有文字稿）。
    final header = find.textContaining('09:00 – 09:03');
    await tester.tap(header);
    await tester.pumpAndSettle();
    expect(find.textContaining('说话人'), findsWidgets); // 展开态：转写行可见

    await tester.tap(header); // 再点一次 → 收起。
    await tester.pumpAndSettle();
    expect(find.textContaining('说话人'), findsNothing);
  });

  testWidgets('未完成片段展开后显示处理说明（处理中两行注释）', (tester) async {
    _tallWindow(tester);
    final backend = DemoBackend();
    await _pump(tester, backend);

    // 14:00 的片段仍是 recorded（未转写完），展开卡片应显示处理说明。
    // 展开体里有进行中的 spinner，不能 pumpAndSettle（永不停止）。
    await tester.tap(find.textContaining('14:00 – 14:00'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('转写已完成（实时 + 整段兜底），正在本机区分说话人……'), findsOneWidget);
  });

  testWidgets('无标题片段的标题回退链：文字稿首句 → 「处理中」', (tester) async {
    _tallWindow(tester);
    final backend = DemoBackend();
    // 清空种子数据，避免其他片段的徽标/标题干扰计数。
    for (final recording in await backend.recordings.all()) {
      await backend.recordings.delete(recording.id);
    }
    final today = DateTime.now();
    final day = DateTime(today.year, today.month, today.day);
    backend.recordings
      ..put(
        _rec(
          'no-title-transcript',
          day,
          hour: 8,
          triage: TriageStatus.confirmed,
          status: ProcessingStatus.denoised,
        ),
      )
      ..put(
        _rec(
          'no-title-empty',
          day,
          hour: 18,
          triage: TriageStatus.pending,
          status: ProcessingStatus.recorded,
        ),
      );
    backend.transcripts.put(
      const Transcript(
        recordingId: 'no-title-transcript',
        utterances: [
          Utterance(start: Duration.zero, end: Duration(seconds: 5), speaker: 1, text: '随手记一句灵感。'),
        ],
      ),
    );
    await _pump(tester, backend);

    // 有文字稿：标题回退到首句（而不是「处理中」占位）。
    expect(find.text('随手记一句灵感。'), findsOneWidget);
    // 无文字稿：标题回退到「处理中」。
    expect(find.text('处理中'), findsOneWidget);
  });

  testWidgets('副标题计数显示；底部隐私说明已移除', (tester) async {
    _tallWindow(tester);
    final backend = DemoBackend();
    await _pump(tester, backend);

    // 副标题只报计数（「点击卡片展开」的辅助说明已删，布局本身解释）。
    // 用正则锚定计数句式：「已确认」单独出现时也会命中 TriageBadge。
    expect(find.textContaining(RegExp(r'已确认 \d+ 段正事 · \d+ 段待你确认')), findsOneWidget);
    expect(find.textContaining('点击卡片'), findsNothing);
    // 页面底部不再常驻隐私说明（隐私承诺在设置页与总结页隐私面板里）。
    expect(find.text('录音保存在本机；正式转写默认在本机完成（可在设置改为发给你自部署的识别服务），判定与总结只发送文字。'), findsNothing);
  });

  testWidgets('正在录制：实时转写行只显示最近 6 行', (tester) async {
    _tallWindow(tester);
    final backend = DemoBackend();
    final lines = [
      for (var i = 1; i <= 8; i++)
        LiveUtterance(
          speaker: 1,
          text: '第$i句话',
          start: Duration(seconds: i),
          partial: i == 8,
        ),
    ];
    await pumpPage(tester, const TodayPage(), [
      ...backend.overrides,
      liveTranscriptProvider.overrideWith((ref) => Stream.value(lines)),
    ]);

    backend.recorder.debugSetStatus(
      RecorderStatus(
        phase: RecorderPhase.recording,
        currentRecordingId: 'live-cap',
        segmentStartedAt: DateTime.now(),
      ),
    );
    await tester.pumpAndSettle();

    // 最早两行被截掉，最近 6 行可见（末尾 partial 行带光标，用包含匹配）。
    expect(find.textContaining('第1句话'), findsNothing);
    expect(find.textContaining('第2句话'), findsNothing);
    for (var i = 3; i <= 8; i++) {
      expect(find.textContaining('第$i句话'), findsOneWidget);
    }

    backend.recorder.debugSetStatus(RecorderStatus.stopped);
    await tester.pumpAndSettle();
  });

  testWidgets('正在录制且未装实时字幕模型：说明行改为补全指引', (tester) async {
    _tallWindow(tester);
    final backend = DemoBackend();
    await pumpPage(tester, const TodayPage(), [
      ...backend.overrides,
      liveAsrReadyProvider.overrideWith((ref) async => false),
      liveTranscriptProvider.overrideWith((ref) => const Stream.empty()),
    ]);

    backend.recorder.debugSetStatus(
      RecorderStatus(
        phase: RecorderPhase.recording,
        currentRecordingId: 'live-missing',
        segmentStartedAt: DateTime.now(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('实时字幕未启用'), findsOneWidget);
    expect(find.textContaining('连续 3 分钟无人说话'), findsNothing);

    backend.recorder.debugSetStatus(RecorderStatus.stopped);
    await tester.pumpAndSettle();
  });

  group('连续记录行', () {
    testWidgets('N > 0：副标题下显示「连续记录 N 天」（演示数据含今天，1 天）', (tester) async {
      _tallWindow(tester);
      final backend = await onboardedBackend();
      await _pump(tester, backend);

      // 演示数据：今天 4 段（seedRecordings），40/42 天前各一段——
      // 连续天数 = 1（昨天断档）。
      expect(find.byKey(const Key('today-streak')), findsOneWidget);
      expect(find.text('连续记录 1 天'), findsOneWidget);
    });

    testWidgets('N = 0：不显示（不空占位）', (tester) async {
      _tallWindow(tester);
      final backend = DemoBackend();
      // 清掉演示录音：今天与昨天都没有 → N=0。
      for (final recording in await backend.recordings.all()) {
        await backend.recordings.delete(recording.id);
      }
      await _pump(tester, backend);

      expect(find.byKey(const Key('today-streak')), findsNothing);
      expect(find.textContaining('连续记录'), findsNothing);
    });

    testWidgets('昨天有今天没有：仍显示（今天还没过完不重置）', (tester) async {
      _tallWindow(tester);
      final backend = DemoBackend();
      for (final recording in await backend.recordings.all()) {
        await backend.recordings.delete(recording.id);
      }
      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      backend.recordings.put(
        Recording(
          id: 'streak-yesterday',
          startedAt: DateTime(yesterday.year, yesterday.month, yesterday.day, 10),
          duration: const Duration(minutes: 1),
          status: ProcessingStatus.completed,
          rawPath: '/demo/streak-yesterday.wav',
        ),
      );
      await _pump(tester, backend);

      expect(find.byKey(const Key('today-streak')), findsOneWidget);
      expect(find.text('连续记录 1 天'), findsOneWidget);
    });

    testWidgets('切到历史日期：连续记录行隐藏（只属于今天）', (tester) async {
      _tallWindow(tester);
      final backend = await onboardedBackend();
      await _pump(tester, backend);
      expect(find.byKey(const Key('today-streak')), findsOneWidget);

      await tester.tap(find.byTooltip('前一天'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('today-streak')), findsNothing);
    });
  });

  testWidgets('时间线加载中：显示加载态，不显示空态', (tester) async {
    final backend = await onboardedBackend();
    final never = Completer<List<Recording>>();
    final repo = _StubRecordings(dayStream: never.future.asStream());
    await pumpPageNoSettle(tester, const TodayPage(), _replaceRecordingRepo(backend, repo));

    expect(find.byType(prism.ActivityIndicator), findsWidgets);
    expect(find.text('今天还没有录音'), findsNothing);
  });

  testWidgets('时间线加载失败：显示加载失败与错误原因，不白屏', (tester) async {
    final backend = await onboardedBackend();
    final repo = _StubRecordings(failDay: true);
    await pumpPage(tester, const TodayPage(), _replaceRecordingRepo(backend, repo));

    expect(find.textContaining('加载失败'), findsOneWidget);
    expect(find.textContaining('db corrupted'), findsOneWidget);
  });
}
