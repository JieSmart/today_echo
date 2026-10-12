/// 文字稿领域模型：一句话（Utterance）、说话人时间片（SpeakerTurn）与整段文字稿。
library;

/// 一句带时间戳的话，来自转写；说话人在后处理阶段归属。
final class Utterance {
  const Utterance({required this.start, required this.end, required this.text, this.speaker});

  /// 相对片段开始的时间。
  final Duration start;
  final Duration end;

  /// 句子文本（SenseVoice 自带标点）。
  final String text;

  /// 说话人编号（从 1 开始）；尚未归属或无法归属时为 null。
  final int? speaker;

  Duration get duration => end - start;

  Utterance copyWith({int? speaker, String? text}) =>
      Utterance(start: start, end: end, text: text ?? this.text, speaker: speaker ?? this.speaker);

  @override
  bool operator ==(Object other) =>
      other is Utterance &&
      other.start == start &&
      other.end == end &&
      other.text == text &&
      other.speaker == speaker;

  @override
  int get hashCode => Object.hash(start, end, text, speaker);

  @override
  String toString() => 'Utterance($start-$end, speaker: $speaker, "$text")';
}

/// 说话人分离输出的时间片：[start, end) 内是 speaker 在说话。
final class SpeakerTurn {
  const SpeakerTurn({required this.start, required this.end, required this.speaker});

  /// 相对片段开始的时间。
  final Duration start;
  final Duration end;

  /// 说话人编号（从 1 开始）。
  final int speaker;

  @override
  bool operator ==(Object other) =>
      other is SpeakerTurn && other.start == start && other.end == end && other.speaker == speaker;

  @override
  int get hashCode => Object.hash(start, end, speaker);

  @override
  String toString() => 'SpeakerTurn($start-$end, #$speaker)';
}

/// 一个录音片段的文字稿。
final class Transcript {
  const Transcript({required this.recordingId, required this.utterances, this.savedAt});

  final String recordingId;

  /// 按时间升序排列的句子。
  final List<Utterance> utterances;

  /// 保存时间；null 表示尚未持久化。
  final DateTime? savedAt;

  /// 纯文本（每句一行），用于全文检索与总结输入。
  String get plainText => utterances.map((u) => u.text).join('\n');

  @override
  bool operator ==(Object other) =>
      other is Transcript &&
      other.recordingId == recordingId &&
      _listEquals(other.utterances, utterances) &&
      other.savedAt == savedAt;

  @override
  int get hashCode => Object.hash(recordingId, Object.hashAll(utterances));

  @override
  String toString() => 'Transcript(${utterances.length} utterances)';

  static bool _listEquals(List<Utterance> a, List<Utterance> b) {
    if (a.length != b.length) {
      return false;
    }
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) {
        return false;
      }
    }
    return true;
  }
}
