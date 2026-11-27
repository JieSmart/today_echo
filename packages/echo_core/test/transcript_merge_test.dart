/// 多路转写合并纯函数的单元测试：互补漏句、重叠去重、全空、时间乱序、
/// 零长句、单路，以及核心断言「合并 ≥ 最优单路」。
library;

import 'package:echo_core/echo_core.dart';
import 'package:test/test.dart';

Utterance u(double startSec, double endSec, String text) => Utterance(
  start: Duration(milliseconds: (startSec * 1000).round()),
  end: Duration(milliseconds: (endSec * 1000).round()),
  text: text,
);

TranscriptPass pass(String name, List<Utterance> utterances) =>
    TranscriptPass(name: name, utterances: utterances);

void main() {
  group('mergeTranscriptPasses', () {
    test('单路输入原样返回（排序后）', () {
      final merged = mergeTranscriptPasses([
        pass('raw+vad', [u(2, 3, '在忙什么'), u(0, 1, '你好')]),
      ]);
      expect(merged.map((x) => x.text), ['你好', '在忙什么']);
    });

    test('互补漏句：某路缺失的区间由另一路补上', () {
      final merged = mergeTranscriptPasses([
        pass('raw+vad', [u(0, 1, '你好'), u(4, 5, '再见')]),
        pass('raw+chunk', [u(2, 3, '在忙什么')]),
      ]);
      expect(merged.map((x) => x.text), ['你好', '在忙什么', '再见']);
    });

    test('重叠去重：重叠超 50% 只留一条，取字数更多的', () {
      final merged = mergeTranscriptPasses([
        pass('raw+vad', [u(0, 2, '今天开会讨论')]),
        pass('raw+chunk', [u(0.2, 1.8, '开会')]),
      ]);
      // 重叠 1.6s / 短句 1.6s = 100% > 50%，同簇；字数多者胜。
      expect(merged, hasLength(1));
      expect(merged.single.text, '今天开会讨论');
    });

    test('低重叠不合并：两句时间错开各保留', () {
      final merged = mergeTranscriptPasses([
        pass('raw+vad', [u(0, 2, '前半句')]),
        pass('raw+chunk', [u(1.9, 3.9, '后半句')]),
      ]);
      // 重叠 0.1s / 2s = 5% < 50%，不同簇。
      expect(merged.map((x) => x.text), ['前半句', '后半句']);
    });

    test('链式重叠：冲突图非两两时，不冲突的句子可并存（字数最大化）', () {
      // 甲乙丙丁(0-2s) 与 甲乙丙(0.8-2.8s) 冲突，甲乙丙 与 甲乙(1.6-3.6s)
      // 冲突，但 甲乙丙丁 与 甲乙 重叠仅 20% 不冲突 → 最优解是两端并存。
      final merged = mergeTranscriptPasses([
        pass('a', [u(0, 2, '甲乙丙丁')]),
        pass('b', [u(0.8, 2.8, '甲乙丙')]),
        pass('c', [u(1.6, 3.6, '甲乙')]),
      ]);
      expect(merged.map((x) => x.text), ['甲乙丙丁', '甲乙']);
    });

    test('同字数取时间跨度更长的（覆盖住对手的区间）', () {
      final merged = mergeTranscriptPasses([
        pass('raw+vad', [u(0.5, 1.5, '一样字数')]),
        pass('raw+chunk', [u(0, 2, '一样字数')]),
      ]);
      expect(merged.single.start, Duration.zero);
      expect(merged.single.end, const Duration(seconds: 2));
    });

    test('全空输入返回空列表', () {
      expect(mergeTranscriptPasses([]), isEmpty);
      expect(
        mergeTranscriptPasses([pass('a', []), pass('b', [])]),
        isEmpty,
      );
    });

    test('纯空白与零长句被丢弃，不出现在结果里', () {
      final merged = mergeTranscriptPasses([
        pass('raw+vad', [u(0, 1, '  '), u(1, 1, '零长'), u(2, 3, '正常')]),
        pass('raw+chunk', [u(0, 0, '零长句'), u(5, 4, '倒置')]),
      ]);
      expect(merged.map((x) => x.text), ['正常']);
    });

    test('时间乱序输入不影响结果：输出按 start 单调递增', () {
      final merged = mergeTranscriptPasses([
        pass('raw+vad', [u(4, 5, '丁'), u(0, 1, '甲')]),
        pass('raw+chunk', [u(3, 3.5, '丙'), u(2, 2.5, '乙')]),
      ]);
      expect(merged.map((x) => x.text), ['甲', '乙', '丙', '丁']);
      for (var i = 1; i < merged.length; i++) {
        expect(
          merged[i].start >= merged[i - 1].start,
          isTrue,
          reason: '输出按 start 单调递增',
        );
        expect(merged[i].end > merged[i].start, isTrue, reason: '不出现零长句');
      }
    });

    test('合并结果不比最优单路差：字数与覆盖时间（互补场景）', () {
      final a = pass('raw+vad', [u(0, 2, '第一句完整'), u(4, 6, '第三句完整')]);
      final b = pass('raw+chunk', [u(2, 4, '第二句完整')]);
      final merged = mergeTranscriptPasses([a, b]);
      expect(charCountOf(merged), greaterThanOrEqualTo(charCountOf(a.utterances)));
      expect(charCountOf(merged), greaterThanOrEqualTo(charCountOf(b.utterances)));
      // 覆盖的语音时间也不减少。
      final mergedSpan = merged.last.end - merged.first.start;
      expect(mergedSpan, greaterThanOrEqualTo(a.utterances.last.end - a.utterances.first.start));
    });

    test('合并结果不比最优单路差：某一路整体更差也不拖累结果', () {
      final a = pass('raw+vad', [
        u(0, 2, '完整的第一句话'),
        u(2, 4, '完整的第二句话'),
        u(4, 6, '完整的第三句话'),
      ]);
      final b = pass('denoised+vad', [u(0, 2, '残句')]);
      final merged = mergeTranscriptPasses([a, b]);
      expect(charCountOf(merged), charCountOf(a.utterances));
      expect(merged.map((x) => x.text), [
        '完整的第一句话',
        '完整的第二句话',
        '完整的第三句话',
      ]);
    });

    test('说话人不从任何一路搬运：结果句 speaker 为 null', () {
      final merged = mergeTranscriptPasses([
        pass('raw+vad', [
          Utterance(
            start: Duration.zero,
            end: const Duration(seconds: 1),
            text: '你好',
            speaker: 3,
          ),
        ]),
      ]);
      expect(merged.single.speaker, isNull);
    });

    test('重叠去重保留更完整一条后，相邻簇边界不受影响', () {
      final merged = mergeTranscriptPasses([
        pass('raw+vad', [u(0, 2, '甲乙丙丁'), u(2.5, 4, '戊己庚')]),
        pass('raw+chunk', [u(0.1, 1.9, '甲乙')]),
      ]);
      expect(merged.map((x) => x.text), ['甲乙丙丁', '戊己庚']);
    });
  });

  group('TranscriptPass.charCount', () {
    test('去空白统计字数', () {
      expect(pass('a', [u(0, 1, '你好 世界'), u(1, 2, '！')]).charCount, 5);
      expect(pass('a', []).charCount, 0);
    });
  });
}
