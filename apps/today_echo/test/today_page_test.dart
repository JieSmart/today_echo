/// 「今日」页测试：时间轴排序与徽标、空态、日期切换。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/ui/demo/demo.dart';
import 'package:today_echo/ui/pages/today/today_page.dart';

import 'helpers.dart';

Future<void> _pump(WidgetTester tester, DemoBackend backend) =>
    pumpPage(tester, const TodayPage(), backend.overrides);

void main() {
  testWidgets('时间轴：按开始时间升序显示当天片段与状态徽标', (tester) async {
    final backend = DemoBackend();
    await _pump(tester, backend);

    // 4 个时间轴行（行式列表不再用 ListTile，用开始时间列定位）。
    expect(find.text('09:00'), findsOneWidget);
    expect(find.text('10:30'), findsOneWidget);
    expect(find.text('14:00'), findsOneWidget);
    expect(find.text('16:00'), findsOneWidget);
    expect(find.text('已转写'), findsOneWidget);
    expect(find.text('已降噪'), findsOneWidget);
    expect(find.text('待处理'), findsOneWidget);
    expect(find.text('失败'), findsOneWidget);

    // 升序：09:00 行在 10:30 行上方。
    final firstTop = tester.getTopLeft(find.text('09:00')).dy;
    final secondTop = tester.getTopLeft(find.text('10:30')).dy;
    expect(firstTop, lessThan(secondTop));
  });

  testWidgets('日期切换到没有录音的一天显示空态', (tester) async {
    final backend = DemoBackend();
    await _pump(tester, backend);

    await tester.tap(find.byTooltip('前一天'));
    await tester.pumpAndSettle();
    expect(find.text('这一天还没有录音'), findsOneWidget);

    await tester.tap(find.byTooltip('后一天'));
    await tester.pumpAndSettle();
    expect(find.text('这一天还没有录音'), findsNothing);
  });

  testWidgets('失败片段显示错误原因', (tester) async {
    final backend = DemoBackend();
    final today = DateTime.now();
    final day = DateTime(today.year, today.month, today.day);
    backend.recordings.put(
      Recording(
        id: 'err-1',
        startedAt: day.add(const Duration(hours: 18)),
        duration: const Duration(seconds: 10),
        status: ProcessingStatus.failed,
        rawPath: '/x.wav',
        error: '转写超时',
      ),
    );
    await _pump(tester, backend);
    expect(find.textContaining('转写超时'), findsOneWidget);
  });
}
