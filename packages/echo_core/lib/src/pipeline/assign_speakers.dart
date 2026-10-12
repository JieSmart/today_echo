/// 把转写句子按时间重叠归属到说话人（纯函数，无副作用）。
///
/// 规则：
/// - 与某说话人时间片有正重叠时，归给重叠最大的那个（并列取时间靠前的）；
/// - 没有任何重叠时，归给时间上最近的片段（间距最小，间距并列取靠前的）；
/// - 时间片列表为空时，句子的 speaker 置为 null。
library;

import '../../echo_core.dart';

/// 按「最大时间重叠、无重叠取最近」把每个句子的 speaker 归属好，返回新的句子列表。
List<Utterance> assignSpeakers(List<Utterance> utterances, List<SpeakerTurn> turns) {
  if (turns.isEmpty) {
    return [
      for (final utterance in utterances)
        Utterance(start: utterance.start, end: utterance.end, text: utterance.text),
    ];
  }
  return [for (final utterance in utterances) _assign(utterance, turns)];
}

Utterance _assign(Utterance utterance, List<SpeakerTurn> turns) {
  // 先找正重叠最大的时间片。
  SpeakerTurn? best;
  var bestOverlap = Duration.zero;
  for (final turn in turns) {
    final overlap = _overlap(utterance, turn);
    if (overlap > bestOverlap) {
      bestOverlap = overlap;
      best = turn;
    }
  }
  final chosen = best ?? _nearest(utterance, turns);
  return Utterance(
    start: utterance.start,
    end: utterance.end,
    text: utterance.text,
    speaker: chosen.speaker,
  );
}

Duration _overlap(Utterance utterance, SpeakerTurn turn) {
  final start = utterance.start > turn.start ? utterance.start : turn.start;
  final end = utterance.end < turn.end ? utterance.end : turn.end;
  final overlap = end - start;
  return overlap > Duration.zero ? overlap : Duration.zero;
}

SpeakerTurn _nearest(Utterance utterance, List<SpeakerTurn> turns) {
  var best = turns.first;
  var bestGap = _gap(utterance, best);
  for (var i = 1; i < turns.length; i++) {
    final gap = _gap(utterance, turns[i]);
    if (gap < bestGap) {
      bestGap = gap;
      best = turns[i];
    }
  }
  return best;
}

/// 句子与时间片的间距（无重叠时的时间距离；相接为 0）。
Duration _gap(Utterance utterance, SpeakerTurn turn) {
  if (turn.start >= utterance.end) {
    return turn.start - utterance.end;
  }
  if (turn.end <= utterance.start) {
    return utterance.start - turn.end;
  }
  return Duration.zero;
}
