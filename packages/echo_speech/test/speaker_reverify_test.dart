/// 声纹质心复校验纯逻辑的单元测试：改判发生、两轮收敛与轮数上限、短段跳过、
/// 相邻同说话人段合并。用二维 fake 嵌入向量做确定性验证（A 沿 x 轴、B 沿 y 轴）。
library;

import 'package:echo_core/echo_core.dart';
import 'package:echo_speech/echo_speech.dart';
import 'package:flutter_test/flutter_test.dart';

/// 造一段复校验输入。
ReverifySegment seg(int speaker, List<double> embedding, {double duration = 2.0}) =>
    ReverifySegment(speaker: speaker, embedding: embedding, durationSeconds: duration);

void main() {
  group('reverifySpeakers', () {
    test('改判发生：被划错人的段在第一轮被改给更相似的说话人', () {
      // A（说话人 0）与 B（说话人 1）的纯段沿各自坐标轴；s5 是被错划进 B 的
      // A 向量段（B 有 6 个纯成员，错划成员对质心的污染足够小）。
      final segments = [
        seg(0, [0.98, 0.02]),
        seg(0, [0.97, 0.03]),
        seg(1, [0.05, 0.95]),
        seg(1, [0.04, 0.96]),
        seg(1, [0.06, 0.94]),
        seg(1, [0.03, 0.97]),
        seg(1, [0.05, 0.95]),
        seg(1, [0.02, 0.98]),
        seg(1, [0.98, 0.02]), // s5：错划段。
      ];
      final result = reverifySpeakers(segments);
      expect(result.speakers[8], 0, reason: '错划段应改判给 A');
      expect(result.speakers, [0, 0, 1, 1, 1, 1, 1, 1, 0]);
      expect(result.changedPerRound, [1, 0], reason: '第一轮改 1 段、第二轮确认收敛');
    });

    test('零改判提前结束：各段归属本就正确时只跑一轮', () {
      final segments = [
        seg(0, [0.99, 0.01]),
        seg(0, [0.98, 0.02]),
        seg(1, [0.01, 0.99]),
        seg(1, [0.02, 0.98]),
      ];
      final result = reverifySpeakers(segments);
      expect(result.speakers, [0, 0, 1, 1]);
      expect(result.changedPerRound, [0]);
    });

    test('轮数上限：maxRounds=1 时只跑一轮，改判仍生效', () {
      final segments = [
        seg(0, [0.98, 0.02]),
        seg(0, [0.97, 0.03]),
        seg(1, [0.05, 0.95]),
        seg(1, [0.04, 0.96]),
        seg(1, [0.06, 0.94]),
        seg(1, [0.03, 0.97]),
        seg(1, [0.05, 0.95]),
        seg(1, [0.02, 0.98]),
        seg(1, [0.98, 0.02]),
      ];
      final result = reverifySpeakers(segments, maxRounds: 1);
      expect(result.changedPerRound, [1]);
      expect(result.speakers[8], 0);
    });

    test('短段跳过：时长不足的段不参与改判、也不污染质心', () {
      // 短段（0.3s）被错划给 A 且嵌入完全是 B 方向：不参与改判（保持 A），
      // 也不把 A 质心拉向 B（A 的纯成员不受影响）。
      final segments = [
        seg(0, [0.99, 0.01]),
        seg(0, [0.98, 0.02]),
        seg(0, [0.02, 0.98], duration: 0.3), // 短段：错划且嵌入不可靠。
        seg(1, [0.03, 0.97]),
        seg(1, [0.04, 0.96]),
      ];
      final result = reverifySpeakers(segments);
      expect(result.speakers[2], 0, reason: '短段不参与改判');
      expect(result.speakers, [0, 0, 0, 1, 1]);
      expect(result.changedPerRound, [0], reason: '质心不受短段污染，无改判');
    });

    test('空嵌入（提取失败）的段与短段同等对待', () {
      final segments = [
        seg(0, [0.99, 0.01]),
        seg(0, const [], duration: 5.0), // 提取失败。
        seg(1, [0.03, 0.97]),
        seg(1, [0.04, 0.96]),
      ];
      final result = reverifySpeakers(segments);
      expect(result.speakers, [0, 0, 1, 1]);
      expect(result.changedPerRound, [0]);
    });

    test('只有一段或空输入时原样返回、不跑轮次', () {
      expect(reverifySpeakers([]).changedPerRound, isEmpty);
      final single = reverifySpeakers([
        seg(0, [1.0, 0.0]),
      ]);
      expect(single.speakers, [0]);
      expect(single.changedPerRound, isEmpty);
    });
  });

  group('mergeAdjacentTurns', () {
    SpeakerTurn turn(double startSec, double endSec, int speaker) => SpeakerTurn(
      start: Duration(milliseconds: (startSec * 1000).round()),
      end: Duration(milliseconds: (endSec * 1000).round()),
      speaker: speaker,
    );

    test('首尾相接的同说话人段合成一片', () {
      final merged = mergeAdjacentTurns([turn(0, 1, 1), turn(1, 2, 1), turn(2, 3.5, 1)]);
      expect(merged, [turn(0, 3.5, 1)]);
    });

    test('跨静音间隙（前片 end < 后片 start）不合并', () {
      final merged = mergeAdjacentTurns([turn(0, 1, 1), turn(1.2, 2, 1)]);
      expect(merged, hasLength(2));
    });

    test('不同说话人首尾相接不合并', () {
      final merged = mergeAdjacentTurns([turn(0, 1, 1), turn(1, 2, 2)]);
      expect(merged, hasLength(2));
    });

    test('少量重叠的同说话人段合并、结束取较晚者', () {
      final merged = mergeAdjacentTurns([turn(0, 1, 2), turn(0.9, 2, 2)]);
      expect(merged, [turn(0, 2, 2)]);
    });

    test('不修改入参列表', () {
      final input = [turn(0, 1, 1), turn(1, 2, 1)];
      mergeAdjacentTurns(input);
      expect(input, hasLength(2));
    });
  });
}
