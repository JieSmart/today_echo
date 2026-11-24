/// 片段卡片「重新转写」按钮：已确认正事卡展开后的操作区提供重转写入口，
/// 运行中禁用并显示「转写中…」，失败在卡内显示红字原因；
/// pending 卡不出现该按钮（防扩散）。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import 'package:today_echo/ui/demo/demo.dart';
import 'package:today_echo/ui/pages/today/today_page.dart';

import 'helpers.dart';

Future<void> _pump(WidgetTester tester, DemoBackend backend) =>
    pumpPage(tester, const TodayPage(), backend.overrides);

void _tallWindow(WidgetTester tester) => setWindowSize(tester, const Size(1000, 2400));

/// 建一段今天已完成、带标题与文字稿的片段（confirmed 可传 TriageStatus.confirmed）。
Recording _rec(String id, DateTime day, {required int hour, required TriageStatus triage}) =>
    Recording(
      id: id,
      startedAt: day.add(Duration(hours: hour)),
      duration: const Duration(minutes: 2),
      status: ProcessingStatus.completed,
      rawPath: '/demo/$id.wav',
      triage: triage,
      title: '测试片段',
    );

void main() {
  testWidgets('confirmed 卡片展开后出现「重新转写」，点击调用注入的动作并转圈禁用', (tester) async {
    _tallWindow(tester);
    // 可控 fake：Completer 挡住完成时机，验证运行中形态。
    final calls = <String>[];
    final gate = Completer<void>();
    final backend = DemoBackend(
      retranscribe: (recordingId) async {
        calls.add(recordingId);
        await gate.future;
      },
    );
    await _pump(tester, backend);

    // demo 种子：今天 09:00 的 confirmed 片段（demo-20260101-090000-000）。
    await tester.tap(find.text('09:00 – 09:03'));
    await tester.pumpAndSettle();

    final button = find.byKey(const Key('retranscribe-clip'));
    expect(button, findsOneWidget);
    expect(find.text('重新转写'), findsOneWidget);

    await tester.tap(button);
    await tester.pump(); // 状态翻转到 running（spinner 常驻动画，不能 pumpAndSettle）

    // fake 收到片段 id。
    expect(calls, ['demo-20260101-090000-000']);
    // 运行中：按钮禁用、文案换成「转写中…」。
    expect(
      tester.widget<prism.OutlinedButton>(find.byKey(const Key('retranscribe-clip'))).onPressed,
      isNull,
    );
    expect(find.text('转写中…'), findsOneWidget);

    // 完成后恢复可点、文案复原。
    gate.complete();
    await tester.pumpAndSettle();
    expect(
      tester.widget<prism.OutlinedButton>(find.byKey(const Key('retranscribe-clip'))).onPressed,
      isNotNull,
    );
    expect(find.text('重新转写'), findsOneWidget);
    expect(find.textContaining('重新转写失败'), findsNothing);
  });

  testWidgets('重转写失败：卡片显示红字原因，按钮恢复可再试', (tester) async {
    _tallWindow(tester);
    final backend = DemoBackend(
      retranscribe: (recordingId) async {
        throw StateError('后处理进行中，请稍后再试');
      },
    );
    await _pump(tester, backend);

    await tester.tap(find.text('09:00 – 09:03'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('retranscribe-clip')));
    await tester.pumpAndSettle();

    // StateError 被包装成纯中文句子展示（不带 Bad state: 前缀）。
    expect(find.text('重新转写失败：后处理进行中，请稍后再试'), findsOneWidget);
    expect(find.textContaining('Bad state'), findsNothing);
    // 按钮恢复可点（可以再试）。
    expect(
      tester.widget<prism.OutlinedButton>(find.byKey(const Key('retranscribe-clip'))).onPressed,
      isNotNull,
    );
  });

  testWidgets('pending 卡片不出现「重新转写」按钮（防扩散）', (tester) async {
    _tallWindow(tester);
    final backend = DemoBackend();
    final day = DateTime.now();
    final today = DateTime(day.year, day.month, day.day);
    backend.recordings.put(_rec('pending-clip', today, hour: 8, triage: TriageStatus.pending));
    backend.transcripts.put(
      Transcript(
        recordingId: 'pending-clip',
        utterances: const [
          Utterance(start: Duration.zero, end: Duration(seconds: 5), speaker: 1, text: '待确认的片段'),
        ],
      ),
    );
    await _pump(tester, backend);

    await tester.tap(find.text('08:00 – 08:02'));
    await tester.pumpAndSettle();

    // 待确认操作区只有「确认 / 删除」。
    expect(find.byKey(const Key('confirm-clip')), findsOneWidget);
    expect(find.byKey(const Key('retranscribe-clip')), findsNothing);
  });
}
