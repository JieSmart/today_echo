/// SpeakerTimeline 组件测试：图例累计发言时长、色块点击跳播、空数据不占位。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/l10n/app_localizations.dart';
import 'package:today_echo/ui/widgets/speaker_timeline.dart';

Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('zh'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(
        body: Center(child: SizedBox(width: 600, child: child)),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('图例按首次出现顺序给出每个说话人的累计发言时长', (tester) async {
    await _pump(
      tester,
      SpeakerTimeline(
        total: const Duration(seconds: 60),
        utterances: const [
          Utterance(start: Duration.zero, end: Duration(seconds: 6), speaker: 2, text: 'b'),
          Utterance(start: Duration(seconds: 6), end: Duration(seconds: 10), speaker: 1, text: 'a'),
          Utterance(
            start: Duration(seconds: 10),
            end: Duration(seconds: 21),
            speaker: 2,
            text: 'b2',
          ),
          Utterance(start: Duration(seconds: 22), end: Duration(seconds: 25), text: '未归属'),
        ],
      ),
    );
    // 说话人 2 先出现排前，累计 6+11=17 秒；说话人 1 累计 4 秒。
    expect(find.text('说话人 2'), findsOneWidget);
    expect(find.text('0:17'), findsOneWidget);
    expect(find.text('说话人 1'), findsOneWidget);
    expect(find.text('0:04'), findsOneWidget);
  });

  testWidgets('点击色块跳播到该句开始时间', (tester) async {
    final seeks = <Duration>[];
    await _pump(
      tester,
      SpeakerTimeline(
        total: const Duration(seconds: 60),
        onSeek: seeks.add,
        utterances: const [
          Utterance(start: Duration.zero, end: Duration(seconds: 6), speaker: 1, text: 'a'),
          Utterance(start: Duration(seconds: 6), end: Duration(seconds: 14), speaker: 2, text: 'b'),
        ],
      ),
    );
    await tester.tap(find.byTooltip('0:06 – 0:14'));
    expect(seeks, [const Duration(seconds: 6)]);
  });

  testWidgets('空转写与零时长都不占位', (tester) async {
    await _pump(tester, const SpeakerTimeline(utterances: [], total: Duration.zero));
    expect(find.text('说话人 1'), findsNothing);
  });
}
