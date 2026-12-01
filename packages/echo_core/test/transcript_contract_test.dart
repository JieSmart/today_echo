/// Transcript / Utterance 的边界：空转录、纯文本、等值/哈希、copyWith 的
/// speaker 语义。纯 DTO 字段本身不重复硬凑，只钉有逻辑的部分。
library;

import 'package:echo_core/echo_core.dart';
import 'package:test/test.dart';

void main() {
  group('Transcript 空与纯文本', () {
    test('空转录 plainText 为空串，不是换行', () {
      const t = Transcript(recordingId: 'r', utterances: []);
      expect(t.plainText, '');
      expect(t.utterances, isEmpty);
    });

    test('纯空白句按原样保留（清理是转写层的职责，DTO 不偷偷改文本）', () {
      const t = Transcript(
        recordingId: 'r',
        utterances: [
          Utterance(start: Duration.zero, end: Duration(seconds: 1), text: '  '),
          Utterance(start: Duration(seconds: 1), end: Duration(seconds: 2), text: '正文'),
        ],
      );
      expect(t.plainText, '  \n正文');
    });

    test('savedAt 不参与 plainText，但参与相等性', () {
      const a = Transcript(recordingId: 'r', utterances: [], savedAt: null);
      final b = Transcript(recordingId: 'r', utterances: const [], savedAt: DateTime(2026, 10, 12));
      expect(a.plainText, b.plainText);
      expect(a, isNot(b));
    });
  });

  group('Transcript 等值与哈希', () {
    const u1 = Utterance(start: Duration.zero, end: Duration(seconds: 1), text: '你好', speaker: 1);
    const u2 = Utterance(
      start: Duration(seconds: 1),
      end: Duration(seconds: 2),
      text: '世界',
      speaker: 2,
    );

    test('句子列表逐项相等才算相等（顺序敏感）', () {
      const a = Transcript(recordingId: 'r', utterances: [u1, u2]);
      const b = Transcript(recordingId: 'r', utterances: [u1, u2]);
      const reordered = Transcript(recordingId: 'r', utterances: [u2, u1]);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(reordered));
    });

    test('recordingId 不同不相等', () {
      const a = Transcript(recordingId: 'a', utterances: [u1]);
      const b = Transcript(recordingId: 'b', utterances: [u1]);
      expect(a, isNot(b));
    });

    test('空转录彼此相等，且与有句子的不相等', () {
      const a = Transcript(recordingId: 'r', utterances: []);
      const b = Transcript(recordingId: 'r', utterances: []);
      const c = Transcript(recordingId: 'r', utterances: [u1]);
      expect(a, b);
      expect(a, isNot(c));
    });

    test('toString 只报句数，不泄露文本', () {
      const t = Transcript(recordingId: 'r', utterances: [u1, u2]);
      expect(t.toString(), 'Transcript(2 utterances)');
      expect(t.toString(), isNot(contains('你好')));
    });
  });

  group('Utterance 边界', () {
    test('duration = end - start（不 clamp，调用方保证时间有效）', () {
      const u = Utterance(start: Duration(seconds: 2), end: Duration(seconds: 5), text: 'x');
      expect(u.duration, const Duration(seconds: 3));
    });

    test('copyWith 可改 text/speaker，未传的字段保留', () {
      const u = Utterance(start: Duration.zero, end: Duration(seconds: 1), text: '旧', speaker: 1);
      final changed = u.copyWith(text: '新', speaker: 2);
      expect(changed.text, '新');
      expect(changed.speaker, 2);
      expect(changed.start, u.start);
      expect(changed.end, u.end);
    });

    test('copyWith(speaker: null) 不会清除已归属的说话人（null 表示未传）', () {
      const u = Utterance(start: Duration.zero, end: Duration(seconds: 1), text: 'x', speaker: 3);
      expect(u.copyWith().speaker, 3);
      expect(u.copyWith(speaker: null).speaker, 3);
    });

    test('等值包含 start/end/text/speaker 四项', () {
      const base = Utterance(
        start: Duration.zero,
        end: Duration(seconds: 1),
        text: 'x',
        speaker: 1,
      );
      expect(base, base.copyWith());
      expect(base, isNot(base.copyWith(speaker: 2)));
      expect(base, isNot(base.copyWith(text: 'y')));
      expect(
        base,
        isNot(
          const Utterance(
            start: Duration(milliseconds: 1),
            end: Duration(seconds: 1),
            text: 'x',
            speaker: 1,
          ),
        ),
      );
    });
  });
}
