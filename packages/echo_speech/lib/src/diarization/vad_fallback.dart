/// 说话人分离的 VAD 回退纯逻辑：pyannote 分段在密集对话（换人停顿 <0.3s）
/// 只切出 1 段、聚类无向量可分时，改用灵敏 VAD 的切分结果做声纹贪心聚类
/// 与短段归并。不依赖原生库，可独立测试。
///
/// 建簇只用时长达标且嵌入非空的段；短段（或嵌入提取失败的段）按
/// 「像哪个簇归哪个簇 → 否则并入时间上最近的长段 → 全是短段归说话人 0」
/// 三步收尾。
library;

import 'dart:math' as math;

import 'package:echo_core/echo_core.dart' show echoLog;

import 'speaker_reverify.dart' show cosineSimilarity;

/// 一段 VAD 切分的回退输入：段在音频里的起始时间（秒）、时长（秒）与 L2
/// 归一化声纹嵌入。
final class FallbackSegment {
  const FallbackSegment({
    required this.startSeconds,
    required this.durationSeconds,
    required this.embedding,
  });

  /// 段在音频里的起始时间（秒），短段归并时用来找时间上最近的长段。
  final double startSeconds;

  /// 段时长（秒）。
  final double durationSeconds;

  /// L2 归一化后的段嵌入；空列表表示提取失败（视为嵌入不可靠）。
  final List<double> embedding;
}

/// 回退指派结果。
final class FallbackAssignment {
  const FallbackAssignment({required this.speakers, required this.clusterCount});

  /// 与输入同序的每段说话人编号（0 起）。
  final List<int> speakers;

  /// 建簇阶段实际形成的簇数。
  final int clusterCount;
}

/// 按 VAD 段指派说话人：返回与 [segments] 同序的每段说话人编号（0 起）。
///
/// - 时长 ≥ [minSegmentSeconds] 且嵌入非空的段按段序贪心建簇：与已有各簇
///   质心（成员嵌入均值后 L2 归一化）算余弦，最高者 ≥ [clusterThreshold]
///   归入并更新质心，否则新开簇；[numSpeakers] 给定且 ≥1 时，簇数达到上限后
///   不再新开，改归最高相似度簇（即使低于阈值），非正或 null 均视为未知人数；
/// - 短段（时长不足或嵌入为空）不参与建簇：先按阈值归最像的簇，归不进的
///   并入时间上最近的长段（继承其说话人），全是短段无长段时全部归说话人 0。
FallbackAssignment assignSpeakersByVadSegments(
  List<FallbackSegment> segments, {
  required double clusterThreshold,
  int? numSpeakers,
  double minSegmentSeconds = 0.6,
}) {
  final speakers = List<int>.filled(segments.length, 0);
  // numSpeakers 非正（<1）没有「约束人数」语义，按未知人数处理。
  final cappedSpeakers = (numSpeakers != null && numSpeakers >= 1) ? numSpeakers : null;
  final isLong = List<bool>.filled(segments.length, false);
  final longIndices = <int>[
    for (var i = 0; i < segments.length; i++)
      if (segments[i].durationSeconds >= minSegmentSeconds && segments[i].embedding.isNotEmpty)
        (isLong[i] = true, i).$2,
  ];
  final shortIndices = <int>[
    for (var i = 0; i < segments.length; i++)
      if (!isLong[i]) i,
  ];

  // 建簇：每簇存成员嵌入的逐维和，质心按需求均值后 L2 归一化。
  final clusterSums = <List<double>>[];
  final clusterSizes = <int>[];

  void join(int cluster, List<double> embedding) {
    final sum = clusterSums[cluster];
    for (var d = 0; d < sum.length; d++) {
      sum[d] += embedding[d];
    }
    clusterSizes[cluster]++;
  }

  for (final i in longIndices) {
    final embedding = segments[i].embedding;
    var best = -1;
    var bestSim = double.negativeInfinity;
    for (var c = 0; c < clusterSums.length; c++) {
      final sim = cosineSimilarity(embedding, _centroid(clusterSums[c], clusterSizes[c]));
      if (sim > bestSim) {
        bestSim = sim;
        best = c;
      }
    }
    if (best != -1 && bestSim >= clusterThreshold) {
      join(best, embedding);
      speakers[i] = best;
    } else if (cappedSpeakers == null || clusterSums.length < cappedSpeakers) {
      clusterSums.add(List<double>.from(embedding));
      clusterSizes.add(1);
      speakers[i] = clusterSums.length - 1;
    } else {
      // 已达人数上限：归最高相似度簇（即使低于阈值）。
      join(best, embedding);
      speakers[i] = best;
    }
  }

  // 短段三步归并：像哪个簇归哪个簇 → 时间上最近的长段 → 全部归 0。
  var joinedByCentroid = 0;
  var joinedByNearest = 0;
  for (final i in shortIndices) {
    final embedding = segments[i].embedding;
    if (clusterSums.isNotEmpty && embedding.isNotEmpty) {
      var best = -1;
      var bestSim = double.negativeInfinity;
      for (var c = 0; c < clusterSums.length; c++) {
        final sim = cosineSimilarity(embedding, _centroid(clusterSums[c], clusterSizes[c]));
        if (sim > bestSim) {
          bestSim = sim;
          best = c;
        }
      }
      if (bestSim >= clusterThreshold) {
        speakers[i] = best;
        joinedByCentroid++;
        continue;
      }
    }
    final nearest = _nearestLongSegment(segments, longIndices, i);
    if (nearest != null) {
      speakers[i] = speakers[nearest];
      joinedByNearest++;
    }
    // 无长段可归：保持 0（全是短段的兜底）。
  }
  echoLog(
    '语音',
    'VAD 回退指派：${longIndices.length} 个长段建 ${clusterSums.length} 簇，'
        '${shortIndices.length} 个短段归并（按质心 $joinedByCentroid、按时间最近 $joinedByNearest）',
  );
  return FallbackAssignment(speakers: speakers, clusterCount: clusterSums.length);
}

/// 簇质心：成员嵌入逐维均值后再 L2 归一化（[memberCount] 为 0 时返回零向量，
/// 余弦按 0 处理）。
List<double> _centroid(List<double> sum, int memberCount) {
  if (memberCount <= 0) return List<double>.filled(sum.length, 0);
  return _l2Normalize([for (final x in sum) x / memberCount]) ?? List<double>.filled(sum.length, 0);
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

/// 与 [segments[i]] 时间上最近的长段下标（段间距取到对方区间的间隔，重叠算 0；
/// 同距取更早的段）；没有长段返回 null。
int? _nearestLongSegment(List<FallbackSegment> segments, List<int> longIndices, int i) {
  int? nearest;
  var nearestGap = double.infinity;
  for (final j in longIndices) {
    final gap = _gapSeconds(segments[i], segments[j]);
    if (gap < nearestGap) {
      nearestGap = gap;
      nearest = j;
    }
  }
  return nearest;
}

double _gapSeconds(FallbackSegment a, FallbackSegment b) {
  final aEnd = a.startSeconds + a.durationSeconds;
  final bEnd = b.startSeconds + b.durationSeconds;
  if (a.startSeconds >= bEnd) return a.startSeconds - bEnd;
  if (b.startSeconds >= aEnd) return b.startSeconds - aEnd;
  return 0;
}
