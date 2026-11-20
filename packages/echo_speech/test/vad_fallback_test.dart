/// VAD 回退指派纯逻辑的单元测试：贪心建簇、短段三步归并（含插话场景）、
/// numSpeakers 约束与非正防御、全短段兜底与嵌入空段处理。
/// 用二维 fake 嵌入向量做确定性验证（A 沿 x 轴、B 沿 y 轴）。
library;

import 'package:echo_speech/echo_speech.dart';
import 'package:flutter_test/flutter_test.dart';

/// 造一段回退输入。
FallbackSegment seg(List<double> embedding, {double start = 0, double duration = 2.0}) =>
    FallbackSegment(startSeconds: start, durationSeconds: duration, embedding: embedding);

void main() {
  group('assignSpeakersByVadSegments', () {
    test('两簇正常分：交替长段按嵌入分成两簇，编号与首段同簇', () {
      final segments = [
        seg([0.98, 0.02], start: 0),
        seg([0.03, 0.97], start: 2),
        seg([0.97, 0.03], start: 4),
        seg([0.02, 0.98], start: 6),
      ];
      final result = assignSpeakersByVadSegments(segments, clusterThreshold: 0.5);
      expect(result.speakers, [0, 1, 0, 1]);
      expect(result.clusterCount, 2);
    });

    test('短段三步归并：与质心够像的直接归簇，不污染质心', () {
      // 短段嵌入是 A 方向，与簇 0 质心相似度超阈值 → 归簇 0。
      final segments = [
        seg([0.98, 0.02], start: 0),
        seg([0.9, 0.1], start: 2, duration: 0.3), // 短段，像 A。
        seg([0.03, 0.97], start: 3),
      ];
      final result = assignSpeakersByVadSegments(segments, clusterThreshold: 0.5);
      expect(result.speakers, [0, 0, 1]);
    });

    test('短段三步归并：归不进簇的并入时间上最近的长段（插话场景，最近的是另一人）', () {
      // 短段是 B 在 A 的两段发言之间的插话，嵌入提取失败（空）→ 按时间最近
      // 归入其后的 B 长段，继承 B 的说话人。
      final segments = [
        seg([0.98, 0.02], start: 0),
        seg(const [], start: 2.2, duration: 0.3), // B 的短插话，嵌入空。
        seg([0.03, 0.97], start: 2.6),
      ];
      final result = assignSpeakersByVadSegments(segments, clusterThreshold: 0.5);
      expect(result.speakers, [0, 1, 1], reason: '插话应并入时间上最近的 B 长段');
    });

    test('短段三步归并：有嵌入但与两簇都不够像时，也并入时间上最近的长段', () {
      // 短段嵌入与 A、B 两簇的相似度都低于阈值，离 A 长段更近。
      final segments = [
        seg([1.0, 0.0], start: 0),
        seg([-0.9, -0.2], start: 1, duration: 0.3), // 与两簇相似度都 < 0.5。
        seg([-0.2, 0.98], start: 4),
      ];
      final result = assignSpeakersByVadSegments(segments, clusterThreshold: 0.5);
      expect(result.speakers, [0, 0, 1], reason: '短段离 A 长段更近，继承 A');
    });

    test('numSpeakers 约束：达到人数上限后不再新开，改归最高相似度簇', () {
      // 三种互不相似的方向的长段，但已知只有 2 人：第三段低于阈值也要归入
      // 已有簇里最像的（这里与两簇相似度都是 0，取先出现的簇 0）。
      final segments = [
        seg([1.0, 0.0, 0.0], start: 0),
        seg([0.0, 1.0, 0.0], start: 2),
        seg([0.0, 0.0, 1.0], start: 4),
      ];
      final result = assignSpeakersByVadSegments(segments, clusterThreshold: 0.5, numSpeakers: 2);
      expect(result.speakers, [0, 1, 0]);
      expect(result.clusterCount, 2);
    });

    test('numSpeakers 约束：低于阈值的段在达上限后归最高相似度簇', () {
      // 第三段与两簇都低于阈值（与 B 相对更近）：无约束时新开簇，约束 2 人
      // 时归簇 1。
      final segments = [
        seg([1.0, 0.0], start: 0),
        seg([0.0, 1.0], start: 2),
        seg([-0.9, 0.2], start: 4), // 与 A 相似度 -0.98、与 B 相似度 0.22。
      ];
      final result = assignSpeakersByVadSegments(segments, clusterThreshold: 0.5, numSpeakers: 2);
      expect(result.speakers, [0, 1, 1], reason: '达人数上限后归最高相似度簇');
      expect(result.clusterCount, 2);
    });

    test('全短段兜底：无长段可归时全部归说话人 0', () {
      final segments = [
        seg([0.98, 0.02], start: 0, duration: 0.3),
        seg([0.03, 0.97], start: 1, duration: 0.3),
        seg(const [], start: 2, duration: 0.3),
      ];
      final result = assignSpeakersByVadSegments(segments, clusterThreshold: 0.5);
      expect(result.speakers, [0, 0, 0]);
      expect(result.clusterCount, 0);
    });

    test('嵌入空段：时长够也不建簇，按时间最近的长段归并', () {
      final segments = [
        seg([0.98, 0.02], start: 0),
        seg(const [], start: 3, duration: 2.0), // 提取失败的长段。
        seg([0.03, 0.97], start: 5),
      ];
      final result = assignSpeakersByVadSegments(segments, clusterThreshold: 0.5);
      expect(result.speakers, [0, 1, 1], reason: '空嵌入长段不建簇，并入最近长段');
      expect(result.clusterCount, 2);
    });

    test('numSpeakers 非正视为未知人数：不崩溃、正常建簇', () {
      // 防御性钉死：numSpeakers <= 0 没有「约束人数」语义，按 null 处理。
      final segments = [
        seg([1.0, 0.0], start: 0),
        seg([0.0, 1.0], start: 2),
      ];
      for (final bad in [0, -1]) {
        final result = assignSpeakersByVadSegments(
          segments,
          clusterThreshold: 0.5,
          numSpeakers: bad,
        );
        expect(result.speakers, [0, 1], reason: 'numSpeakers=$bad');
        expect(result.clusterCount, 2, reason: 'numSpeakers=$bad');
      }
    });

    test('空输入返回空结果', () {
      final result = assignSpeakersByVadSegments(const [], clusterThreshold: 0.5);
      expect(result.speakers, isEmpty);
      expect(result.clusterCount, 0);
    });
  });
}
