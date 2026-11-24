/// 「选择日期」日历测试：页头日期点击弹出日历、翻月、有数据日期的打点
/// （含「选中日不显示点」）、点选日期跳转（面板关闭 + 页头/时间轴变化）、
/// 未来日期禁用。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import 'package:today_echo/ui/demo/demo.dart';
import 'package:today_echo/ui/pages/today/today_page.dart';

import 'helpers.dart';

Future<void> _pump(WidgetTester tester, DemoBackend backend) =>
    pumpPage(tester, const TodayPage(), backend.overrides);

/// 加高窗口：整页内容一次排开，避免滚动查找。
void _tallWindow(WidgetTester tester) => setWindowSize(tester, const Size(1000, 2400));

String _pad2(int v) => v.toString().padLeft(2, '0');

Key _dayKey(DateTime day) => Key('calendar-day-${day.year}-${_pad2(day.month)}-${_pad2(day.day)}');

Key _dotKey(DateTime day) => Key('calendar-dot-${day.year}-${_pad2(day.month)}-${_pad2(day.day)}');

void main() {
  testWidgets('点击页头日期打开日历：月标题 + 星期行，点外部关闭', (tester) async {
    _tallWindow(tester);
    final backend = DemoBackend();
    await _pump(tester, backend);

    await tester.tap(find.byTooltip('选择日期'));
    await tester.pumpAndSettle();

    // 月标题（intl yMMMM，zh 为「2026年10月」）。
    final now = DateTime.now();
    expect(find.text('${now.year}年${now.month}月'), findsOneWidget);
    // 星期标题行（intl 'E' zh 为「周一…」）与今天环形格子。
    expect(find.text('周一'), findsOneWidget);
    expect(find.byKey(_dayKey(now)), findsOneWidget);

    // 点对话框外部（barrier）关闭，不做任何跳转。
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(find.text('${now.year}年${now.month}月'), findsNothing);
    expect(find.text('${now.month}月${now.day}日'), findsOneWidget);
  });

  testWidgets('翻月：上/下个月按钮切换月标题', (tester) async {
    _tallWindow(tester);
    final backend = DemoBackend();
    await _pump(tester, backend);

    await tester.tap(find.byTooltip('选择日期'));
    await tester.pumpAndSettle();

    final now = DateTime.now();
    // 上个月（DateTime(month-1) 自动跨年归一）。
    await tester.tap(find.byTooltip('上个月'));
    await tester.pumpAndSettle();
    final prevMonth = DateTime(now.year, now.month - 1);
    expect(find.text('${prevMonth.year}年${prevMonth.month}月'), findsOneWidget);

    // 连按两次「下个月」→ 下个月。
    await tester.tap(find.byTooltip('下个月'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('下个月'));
    await tester.pumpAndSettle();
    final nextMonth = DateTime(now.year, now.month + 1);
    expect(find.text('${nextMonth.year}年${nextMonth.month}月'), findsOneWidget);
  });

  testWidgets('有数据的日期打琥珀点；选中日不显示点（选中样式已表达）', (tester) async {
    _tallWindow(tester);
    final backend = DemoBackend();
    final now = DateTime.now();
    // 种子里 40/42 天前的远 past 片段会随运行日期落进不同月份（如 10 月
    // 下旬运行时恰好落在上个月），先清掉今天之前的种子，让「上个月只有
    // 10 号有数据」的断言与运行日期无关。
    final today = DateTime(now.year, now.month, now.day);
    for (final r in await backend.recordings.all()) {
      if (r.startedAt.isBefore(today)) {
        await backend.recordings.delete(r.id);
      }
    }
    // 上个月 10 号造一段录音（显式铺一个确定有数据的日子）。
    backend.recordings.put(
      Recording(
        id: 'cal-dot-1',
        startedAt: DateTime(now.year, now.month - 1, 10, 9),
        duration: const Duration(minutes: 2),
        status: ProcessingStatus.completed,
        rawPath: '/demo/cal-dot-1.wav',
        triage: TriageStatus.confirmed,
        title: '日历打点样例',
      ),
    );
    await _pump(tester, backend);

    await tester.tap(find.byTooltip('选择日期'));
    await tester.pumpAndSettle();

    // 今天：种子数据里有多段录音，但今天同时是选中日 → 不显示点。
    expect(find.byKey(_dotKey(now)), findsNothing);

    // 上个月：10 号有点，11 号没有。
    await tester.tap(find.byTooltip('上个月'));
    await tester.pumpAndSettle();
    final prevMonth = DateTime(now.year, now.month - 1);
    expect(find.byKey(_dotKey(DateTime(prevMonth.year, prevMonth.month, 10))), findsOneWidget);
    expect(find.byKey(_dotKey(DateTime(prevMonth.year, prevMonth.month, 11))), findsNothing);
  });

  testWidgets('英文 locale：月标题/星期行按 intl 英文格式（zh/en 各验，M11）', (tester) async {
    _tallWindow(tester);
    final backend = DemoBackend();
    await pumpPage(tester, const TodayPage(), backend.overrides, locale: const Locale('en'));

    await tester.tap(find.byTooltip('Pick a date'));
    await tester.pumpAndSettle();

    // DateFormat.yMMMM(en) = 「October 2026」；DateFormat.E(en) = Mon…Sun。
    final now = DateTime.now();
    final expectedMonth = DateFormat.yMMMM('en').format(DateTime(now.year, now.month));
    expect(find.text(expectedMonth), findsOneWidget);
    expect(find.text('Mon'), findsOneWidget);
  });

  testWidgets('点选日期跳转：面板关闭，页头日期与时间轴随之变化', (tester) async {
    _tallWindow(tester);
    final backend = DemoBackend();
    final now = DateTime.now();
    backend.recordings.put(
      Recording(
        id: 'cal-pick-1',
        startedAt: DateTime(now.year, now.month - 1, 10, 9),
        duration: const Duration(minutes: 2),
        status: ProcessingStatus.completed,
        rawPath: '/demo/cal-pick-1.wav',
        triage: TriageStatus.confirmed,
        title: '日历跳转样例',
      ),
    );
    await _pump(tester, backend);

    await tester.tap(find.byTooltip('选择日期'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('上个月'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_dayKey(DateTime(now.year, now.month - 1, 10))));
    await tester.pumpAndSettle();

    // 面板已关闭。
    final prevMonth = DateTime(now.year, now.month - 1);
    expect(find.text('${prevMonth.year}年${prevMonth.month}月'), findsNothing);
    // 页头日期跳到了 10月10日，时间轴显示当天片段（09:00 开始，2 分钟）。
    expect(find.text('${prevMonth.month}月10日'), findsOneWidget);
    expect(find.textContaining('09:00 – 09:02'), findsOneWidget);
  });

  testWidgets('未来日期禁用：置灰不可点，点击不关闭面板', (tester) async {
    _tallWindow(tester);
    final backend = DemoBackend();
    await _pump(tester, backend);

    await tester.tap(find.byTooltip('选择日期'));
    await tester.pumpAndSettle();

    final now = DateTime.now();
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final futureDay = now.day + 2;
    // 月末极端边界（今天接近月底没有「后天」可测）时跳过断言。
    if (futureDay > daysInMonth) {
      return;
    }
    final future = DateTime(now.year, now.month, futureDay);

    // 未来格子的 PressSurface.onPressed 为 null（禁用）。
    final cell = tester.widget<prism.PressSurface>(find.byKey(_dayKey(future)));
    expect(cell.onPressed, isNull);

    // 点击不关闭面板（仍在当前月份标题上）。
    await tester.tap(find.byKey(_dayKey(future)));
    await tester.pumpAndSettle();
    expect(find.text('${now.year}年${now.month}月'), findsOneWidget);
  });
}
