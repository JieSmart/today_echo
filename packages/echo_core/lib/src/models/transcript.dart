/// 文字稿的领域模型：一句话（Utterance）、说话人区间（SpeakerTurn）与整段文字稿（Transcript）。
library;

/// 转写出的一句话，带在片段内的起止偏移与说话人编号。
final class Utterance {
  const Utterance({required this.start, required this.end, required this.text, this.speaker = 1});

  /// 在片段内的开始偏移。
  final Duration start;

  /// 在片段内的结束偏移。
  final Duration end;

  /// 说话人编号，从 1 开始；未做说话人分离时为 1。
  final int speaker;

  final String text;

  Utterance copyWith({Duration? start, Duration? end, int? speaker, String? text}) => Utterance(
    start: start ?? this.start,
    end: end ?? this.end,
    speaker: speaker ?? this.speaker,
    text: text ?? this.text,
  );

  @override
  bool operator ==(Object other) =>
      other is Utterance &&
      other.start == start &&
      other.end == end &&
      other.speaker == speaker &&
      other.text == text;

  @override
  int get hashCode => Object.hash(start, end, speaker, text);

  @override
  String toString() => 'Utterance($start, spk$speaker)';
}

/// 说话人分离给出的时间区间。
final class SpeakerTurn {
  const SpeakerTurn({required this.start, required this.end, required this.speaker});

  final Duration start;
  final Duration end;

  /// 说话人编号，从 1 开始。
  final int speaker;

  @override
  bool operator ==(Object other) =>
      other is SpeakerTurn && other.start == start && other.end == end && other.speaker == speaker;

  @override
  int get hashCode => Object.hash(start, end, speaker);
}

/// 某个录音片段的文字稿。
final class Transcript {
  const Transcript({required this.recordingId, required this.utterances});

  final String recordingId;

  /// 按时间升序的句子。
  final List<Utterance> utterances;

  /// 全部句子按行拼接的纯文本。
  String get plainText => utterances.map((u) => u.text).join('\n');

  Transcript copyWith({String? recordingId, List<Utterance>? utterances}) => Transcript(
    recordingId: recordingId ?? this.recordingId,
    utterances: utterances ?? this.utterances,
  );

  @override
  bool operator ==(Object other) =>
      other is Transcript &&
      other.recordingId == recordingId &&
      _listEquals(other.utterances, utterances);

  @override
  int get hashCode => Object.hash(recordingId, Object.hashAll(utterances));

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
