/// SpeakerTimeline 组件测试：点按 seek、把手拖动「只预览、松手 seek 一次」、
/// 进度层 / 播放头随 position 定位、拖动时间气泡、语义提示、极端尺寸。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import 'package:today_echo/ui/widgets/speaker_timeline.dart';

import 'helpers.dart';

/// 宽 600 的 PrismApp 壳（pumpPage，locale 中文、无动画）。
Future<void> _pump(WidgetTester tester, Widget child, {double width = 600}) async {
  await pumpPage(
    tester,
    Center(
      child: SizedBox(width: width, child: child),
    ),
    const [],
  );
}

const _handle = Key('timeline-handle');

final _utterances = <Utterance>[
  Utterance(start: Duration.zero, end: const Duration(seconds: 6), speaker: 1, text: 'a'),
  Utterance(
    start: const Duration(seconds: 6),
    end: const Duration(seconds: 14),
    speaker: 2,
    text: 'b',
  ),
];

/// 把手中心相对时间轴左缘的 x（判断进度位置）。
double _handleX(WidgetTester tester) {
  final timeline = tester.getTopLeft(find.byType(SpeakerTimeline));
  return tester.getCenter(find.byKey(_handle)).dx - timeline.dx;
}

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

  testWidgets('拖把手：拖动中只出预览、不 seek；松手恰好 seek 一次并出时间气泡', (tester) async {
    final seeks = <Duration>[];
    await _pump(
      tester,
      SpeakerTimeline(
        utterances: _utterances,
        total: const Duration(seconds: 60),
        position: const Duration(seconds: 15),
        onSeek: seeks.add,
      ),
    );
    // 起手在把手中心（15s 处 = 150px），分两步拖到 1/2（300px）——两步
    // 移入避免合成手势 acceptance 位置的不确定性。
    final gesture = await tester.startGesture(tester.getCenter(find.byKey(_handle)));
    await gesture.moveBy(const Offset(75, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(75, 0));
    await tester.pump();
    // 拖动中：还没有 seek，气泡显示预览时间（30s = 0:30）。
    expect(seeks, isEmpty);
    expect(find.text('0:30'), findsOneWidget);
    await gesture.up();
    await tester.pump();
    // 松手：只 seek 一次，落点按比例；气泡消失。
    expect(seeks, [const Duration(seconds: 30)]);
    expect(find.text('0:30'), findsNothing);
  });

  testWidgets('进度层 / 播放头随 position 定位；越界位置夹到端点', (tester) async {
    await _pump(
      tester,
      SpeakerTimeline(
        utterances: _utterances,
        total: const Duration(seconds: 60),
        position: const Duration(seconds: 30),
        onSeek: (_) {},
      ),
    );
    expect(_handleX(tester), moreOrLessEquals(300, epsilon: 0.5));

    // 位置 45s → 3/4 处（450px）。
    await _pump(
      tester,
      SpeakerTimeline(
        utterances: _utterances,
        total: const Duration(seconds: 60),
        position: const Duration(seconds: 45),
        onSeek: (_) {},
      ),
    );
    expect(_handleX(tester), moreOrLessEquals(450, epsilon: 0.5));

    // 越界 61s → 夹到右端（600px），不崩。
    await _pump(
      tester,
      SpeakerTimeline(
        utterances: _utterances,
        total: const Duration(seconds: 60),
        position: const Duration(seconds: 61),
        onSeek: (_) {},
      ),
    );
    expect(_handleX(tester), moreOrLessEquals(600, epsilon: 0.5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('无播放位置但可 seek：把手画在 0 处（首次展开也看得到可拖迹象）', (tester) async {
    await _pump(
      tester,
      SpeakerTimeline(utterances: _utterances, total: const Duration(seconds: 60), onSeek: (_) {}),
    );
    expect(find.byKey(_handle), findsOneWidget);
    expect(_handleX(tester), moreOrLessEquals(0, epsilon: 0.5));
  });

  testWidgets('语义层给出「拖动定位」提示', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(
      tester,
      SpeakerTimeline(utterances: _utterances, total: const Duration(seconds: 60), onSeek: (_) {}),
    );
    expect(find.bySemanticsLabel('拖动定位'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('暗色主题下同样渲染进度层与把手，不崩', (tester) async {
    await pumpPage(
      tester,
      Center(
        child: SizedBox(
          width: 600,
          child: SpeakerTimeline(
            utterances: _utterances,
            total: const Duration(seconds: 60),
            position: const Duration(seconds: 30),
            onSeek: (_) {},
          ),
        ),
      ),
      const [],
      themeMode: prism.ThemeMode.dark,
    );
    expect(find.byKey(_handle), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('极端条件：320px 窄宽 + textScaler 2.0、时长 0、单句、句子超出总时长，都不溢出', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    // 窄宽 320、单句且句子超出总时长（total 5s，句末 9s → span 取 9s）。
    await _pump(
      tester,
      SpeakerTimeline(
        utterances: [
          Utterance(start: Duration.zero, end: const Duration(seconds: 9), speaker: 1, text: 'a'),
        ],
        total: const Duration(seconds: 5),
        position: const Duration(seconds: 3),
        onSeek: (_) {},
      ),
      width: 320,
    );
    expect(tester.takeException(), isNull);
    // 零时长 / 空转写不占位。
    await _pump(tester, const SpeakerTimeline(utterances: [], total: Duration.zero));
    await _pump(tester, const SpeakerTimeline(utterances: [], total: Duration.zero, onSeek: null));
    expect(tester.takeException(), isNull);
  });
}
