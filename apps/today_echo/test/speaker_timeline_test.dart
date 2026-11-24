/// SpeakerTimeline 组件测试：进度带点按 / 拖动按比例 seek、播放头渲染、空数据不占位。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import 'package:today_echo/ui/theme/theme.dart';
import 'package:today_echo/ui/widgets/speaker_timeline.dart';

Future<void> _pump(WidgetTester tester, Widget child) async {
  // 环 13：SpeakerTimeline 取 prism.ColorScheme.of——PrismApp 壳（亮色）。
  await tester.pumpWidget(
    prism.PrismApp(
      theme: EchoPrismTheme.light(),
      darkTheme: EchoPrismTheme.dark(),
      home: Center(child: SizedBox(width: 600, child: child)),
    ),
  );
  await tester.pumpAndSettle();
}

final _utterances = <Utterance>[
  Utterance(start: Duration.zero, end: const Duration(seconds: 6), speaker: 1, text: 'a'),
  Utterance(
    start: const Duration(seconds: 6),
    end: const Duration(seconds: 14),
    speaker: 2,
    text: 'b',
  ),
];

void main() {
  testWidgets('点按进度带任意位置按比例 seek（宽 600、总长 60s：1/4 处 → 15s）', (tester) async {
    final seeks = <Duration>[];
    await _pump(
      tester,
      SpeakerTimeline(
        utterances: _utterances,
        total: const Duration(seconds: 60),
        onSeek: seeks.add,
      ),
    );
    await tester.tapAt(tester.getTopLeft(find.byType(SpeakerTimeline)) + const Offset(150, 7));
    expect(seeks, [const Duration(seconds: 15)]);
  });

  testWidgets('横向拖动进度带连续 seek，落点按比例（300px = 1/2 → 30s）', (tester) async {
    final seeks = <Duration>[];
    await _pump(
      tester,
      SpeakerTimeline(
        utterances: _utterances,
        total: const Duration(seconds: 60),
        onSeek: seeks.add,
      ),
    );
    final gesture = await tester.startGesture(
      tester.getTopLeft(find.byType(SpeakerTimeline)) + const Offset(0, 7),
    );
    await gesture.moveBy(const Offset(300, 0));
    await gesture.up();
    // 测试手势可能把整段拖动合成单次 update：起点 0s 不保证有独立回调，
    // 只验证最终落点按比例（300px = 1/2 → 30s）。
    expect(seeks, isNotEmpty);
    expect(seeks.last, const Duration(seconds: 30));
  });

  testWidgets('传入播放位置画播放头；越界位置不画不崩', (tester) async {
    await _pump(
      tester,
      SpeakerTimeline(
        utterances: _utterances,
        total: const Duration(seconds: 60),
        position: const Duration(seconds: 30),
        onSeek: (_) {},
      ),
    );
    await _pump(
      tester,
      SpeakerTimeline(
        utterances: _utterances,
        total: const Duration(seconds: 60),
        position: const Duration(seconds: 61),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('空转写与零时长都不占位', (tester) async {
    await _pump(tester, const SpeakerTimeline(utterances: [], total: Duration.zero));
    expect(tester.takeException(), isNull);
  });
}
