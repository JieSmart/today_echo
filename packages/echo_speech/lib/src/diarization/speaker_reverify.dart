/// 说话人分离的声纹复校验纯逻辑：按「段嵌入 vs 说话人质心」的余弦相似度改判，
/// 以及相邻同说话人段时间片合并。不依赖原生库，可独立测试。
///
/// 分离器（分段 + 快速聚类）偶尔把个别段划错人：该段声纹与「自己质心」的
/// 相似度明显低于与「另一质心」的相似度。复校验按轮改判、改判后重算质心，
/// 总轮数有上限、某轮零改判提前结束。
library;

import 'dart:math' as math;

import 'package:echo_core/echo_core.dart' show SpeakerTurn, echoLog;

/// 一段的复校验输入：分离器给出的说话人编号（0 起）、L2 归一化后的段嵌入
/// 与段时长（秒）。
final class ReverifySegment {
  const ReverifySegment({
    required this.speaker,
    required this.embedding,
    required this.durationSeconds,
  });

  final int speaker;
  final List<double> embedding;

  /// 段时长（秒）：短于 [reverifySpeakers] 的 minSegmentSeconds 的段视为嵌入
  /// 不可靠——不参与改判、也不参与质心，保持分离器原判。
  final double durationSeconds;
}

/// 复校验结果。
final class ReverifyResult {
  const ReverifyResult({required this.speakers, required this.changedPerRound});

  /// 与输入同序的每段最终说话人编号（0 起）。
  final List<int> speakers;

  /// 每轮的改判段数（按轮顺序）。某轮零改判提前结束时不再出现下一轮，
  /// 因此长度 ≤ maxRounds。
  final List<int> changedPerRound;
}

/// 质心复校验：返回与 [segments] 同序的每段改判后说话人编号（0 起）。
///
/// - 时长不足 [minSegmentSeconds] 或嵌入为空（提取失败）的段不参与改判也不
///   参与质心（嵌入不可靠），保持分离器原判；
/// - 每轮先按当前归属算各说话人的质心（成员嵌入均值后再 L2 归一化）；
/// - 每段与自己质心的余弦相似度低于 [threshold]（不是「有点像两个质心」，
///   而是「确实不像自己」），且与全部其他质心里最高者的差距超过 [margin]
///   时，改判给最像的说话人；
/// - 一轮内的改判基于轮首质心同步决定、统一应用，避免同轮内级联；
/// - 最多 [maxRounds] 轮，某轮零改判提前结束；每轮改判数记 echoLog。
ReverifyResult reverifySpeakers(
  List<ReverifySegment> segments, {
  double margin = 0.10,
  double threshold = 0.30,
  int maxRounds = 2,
  double minSegmentSeconds = 0.6,
}) {
  // 与 segments 同序的最终编号；短段 / 空嵌入（嵌入不可靠）保持原判。
  final result = <int>[for (final s in segments) s.speaker];
  final eligible = <int>[
    for (var i = 0; i < segments.length; i++)
      if (segments[i].durationSeconds >= minSegmentSeconds && segments[i].embedding.isNotEmpty) i,
  ];
  final changedPerRound = <int>[];
  if (eligible.length >= 2) {
    var assignment = <int>[for (final i in eligible) segments[i].speaker];
    for (var round = 1; round <= maxRounds; round++) {
      final centroids = _centroids(eligible, segments, assignment);
      if (centroids.length < 2) {
        // 只剩一个说话人：无改判对象，提前结束。
        echoLog('语音', '声纹复校验第 $round 轮：仅 1 个说话人，跳过');
        break;
      }
      final next = List<int>.of(assignment);
      var changed = 0;
      for (var j = 0; j < eligible.length; j++) {
        final embedding = segments[eligible[j]].embedding;
        final ownSim = cosineSimilarity(embedding, centroids[assignment[j]]!);
        var bestSpeaker = -1;
        var bestSim = double.negativeInfinity;
        for (final entry in centroids.entries) {
          if (entry.key == assignment[j]) continue;
          final sim = cosineSimilarity(embedding, entry.value);
          if (sim > bestSim) {
            bestSim = sim;
            bestSpeaker = entry.key;
          }
        }
        if (bestSpeaker != -1 && bestSim - ownSim > margin && ownSim < threshold) {
          next[j] = bestSpeaker;
          changed++;
        }
      }
      echoLog('语音', '声纹复校验第 $round 轮：改判 $changed 段');
      changedPerRound.add(changed);
      assignment = next;
      if (changed == 0) break;
    }
    for (var j = 0; j < eligible.length; j++) {
      result[eligible[j]] = assignment[j];
    }
  }
  return ReverifyResult(speakers: result, changedPerRound: changedPerRound);
}

/// 各说话人的质心：成员嵌入逐维均值后再 L2 归一化（只算 [indices] 里的段，
/// 按当前 [assignment] 归组）。
Map<int, List<double>> _centroids(
  List<int> indices,
  List<ReverifySegment> segments,
  List<int> assignment,
) {
  final sums = <int, List<double>>{};
  for (var j = 0; j < indices.length; j++) {
    final emb = segments[indices[j]].embedding;
    final sum = sums.putIfAbsent(assignment[j], () => List<double>.filled(emb.length, 0.0));
    for (var d = 0; d < emb.length; d++) {
      sum[d] += emb[d];
    }
  }
  return {for (final entry in sums.entries) entry.key: _l2Normalize(entry.value)!};
}

/// L2 归一化；零向量（无效嵌入）返回 null。
List<double>? _l2Normalize(List<double> v) {
  var norm = 0.0;
  for (final x in v) {
    norm += x * x;
  }
  norm = math.sqrt(norm);
  if (norm == 0) return null;
  return [for (final x in v) x / norm];
}

/// 余弦相似度（按向量长度归一，输入是否预先归一化不影响结果）。
double cosineSimilarity(List<double> a, List<double> b) {
  final n = math.min(a.length, b.length);
  var dot = 0.0;
  var na = 0.0;
  var nb = 0.0;
  for (var i = 0; i < n; i++) {
    dot += a[i] * b[i];
    na += a[i] * a[i];
    nb += b[i] * b[i];
  }
  if (na == 0 || nb == 0) return 0;
  return dot / (math.sqrt(na) * math.sqrt(nb));
}

/// 合并相邻的同说话人时间片：编号相同且首尾相接（含少量重叠）的片合成一片，
/// 跨静音间隙（前片 end < 后片 start）不合并。返回新的列表。
List<SpeakerTurn> mergeAdjacentTurns(List<SpeakerTurn> turns) {
  final merged = <SpeakerTurn>[];
  for (final turn in turns) {
    final last = merged.isEmpty ? null : merged.last;
    if (last != null && last.speaker == turn.speaker && turn.start <= last.end) {
      merged[merged.length - 1] = SpeakerTurn(
        start: last.start,
        end: turn.end > last.end ? turn.end : last.end,
        speaker: last.speaker,
      );
      continue;
    }
    merged.add(turn);
  }
  return merged;
}
