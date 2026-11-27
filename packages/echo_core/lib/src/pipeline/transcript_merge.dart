/// 多路转写结果的合并纯函数：把 2–3 路（不同切分方式/输入音频）的识别句子
/// 按时间轴对齐合并成一份文字稿。
///
/// 动机（工单 jiedev/today_echo#1 第二轮）：sherpa 离线识别是确定性的，同一条
/// 路径重跑没有信息增益；「重复识别」必须来自不同的处理路径（VAD 切分 vs 整段
/// 分块、原始音频 vs 降噪音频），每路各有强弱（VAD 漏切、降噪电平退化、分块
/// 边界截词）。合并取各时间区间里「更完整」的句子组合，并保证结果不比最优
/// 单路差。
///
/// 算法是加权区间调度（weighted interval scheduling）：全部句子按结束时间
/// 排序，从中选一个「任意两句重叠都不超过阈值」的子集，使总字数最大——
/// 任一单路的句子天然互不重叠，因此必然是合法子集，最优解的总字数由此
/// ≥ 任一单路（这条不变量有单测把守）。平局依次比句数（多者胜，保住句级
/// 边界——整段分块路的一整句不该吞掉 VAD 路切出的多个真实句子）与覆盖时长。
///
/// 只处理文本与时间；说话人在合并后由 assignSpeakers 重新归属，不从任何一路
/// 搬运。
library;

import '../models/transcript.dart';

/// 一路识别结果：路名（日志用）与该路产出的句子（时间相对片段开头）。
final class TranscriptPass {
  const TranscriptPass({required this.name, required this.utterances});

  /// 路名，如 `raw+vad`、`raw+chunk`、`denoised+vad`。
  final String name;

  final List<Utterance> utterances;

  /// 该路总字数（不含空白；用于日志与「合并 ≥ 最优单路」断言）。
  int get charCount => charCountOf(utterances);
}

/// 一组句子的去空白总字数：日志与「合并 ≥ 最优单路」断言共用。
int charCountOf(List<Utterance> utterances) => utterances.fold(
  0,
  (sum, u) => sum + u.text.replaceAll(RegExp(r'\s'), '').length,
);

/// 合并多路识别结果。
///
/// 规则：
/// - 零长句与纯空白句先丢弃；输出按 start 单调递增、end > start；
/// - 重叠超过 [maxOverlapFraction]（默认 50%，按较短句的时长算）的两句视为
///   冲突，不能同时入选；互不冲突的句子可并存（互补漏句由此自然补上）；
/// - 在互不冲突的前提下最大化总字数；字数并列时句数多者优先（细粒度路
///   保留句间边界），再并列时覆盖时长长者优先。
///
/// [passes] 为空或全部为空结果时返回空列表。
List<Utterance> mergeTranscriptPasses(
  List<TranscriptPass> passes, {
  double maxOverlapFraction = 0.5,
}) {
  // 全部句子（带去空白字数），先丢弃零长句与纯空白句。
  final entries = <_Entry>[];
  for (final pass in passes) {
    for (final utterance in pass.utterances) {
      if (utterance.end <= utterance.start) continue;
      final text = utterance.text.trim();
      if (text.isEmpty) continue;
      entries.add(
        _Entry(
          utterance: Utterance(start: utterance.start, end: utterance.end, text: text),
          chars: text.replaceAll(RegExp(r'\s'), '').length,
        ),
      );
    }
  }
  if (entries.isEmpty) return const [];

  // 按 end 排序（end 相同按 start），做加权区间调度。
  entries.sort((a, b) {
    final byEnd = a.utterance.end.compareTo(b.utterance.end);
    return byEnd != 0 ? byEnd : a.utterance.start.compareTo(b.utterance.start);
  });

  // best[i]：考虑前 i+1 句（按 end 排序）时的最优解（值 + 选中的句子）。
  // 转移：要么不选第 i 句（best[i-1]），要么选它（它的权重 + 与它不冲突的
  // 之前句子的最优解）。冲突 = 重叠比例 > 阈值。
  final n = entries.length;
  final best = List<_Solution>.filled(n, _Solution.empty, growable: false);
  for (var i = 0; i < n; i++) {
    // 不选第 i 句。
    var candidate = i > 0 ? best[i - 1] : _Solution.empty;
    // 选第 i 句：找与它不冲突的前缀最优。
    var prefix = _Solution.empty;
    for (var j = i - 1; j >= 0; j--) {
      if (!_conflicts(entries[i], entries[j], maxOverlapFraction)) {
        // j 按 end 递减，第一个不冲突的 j 之后所有更早结束的句子也可能
        // 冲突（时间上更早、可能被 i 覆盖），继续找「与 i 不冲突」的最优
        // 前缀：从 j 往左第一个与 i 不冲突处断开即可——更早的句子若与 i
        // 冲突必然 end 更晚？不成立，直接线性收集所有与 i 不冲突的 j 中
        // 下标最大者作为前缀（best[j] 已含全部 end ≤ j.end 的选择）。
        prefix = best[j];
        break;
      }
    }
    final withI = prefix + _Single(entries[i]);
    candidate = _betterOf(candidate, withI);
    best[i] = candidate;
  }
  return [
    for (final entry in best[n - 1].entries) entry.utterance,
  ]..sort((a, b) => a.start.compareTo(b.start));
}

/// 两句是否冲突：重叠超过较短句时长的 [maxOverlapFraction] 比例。
bool _conflicts(_Entry a, _Entry b, double maxOverlapFraction) {
  final u1 = a.utterance;
  final u2 = b.utterance;
  final start = u1.start > u2.start ? u1.start : u2.start;
  final end = u1.end < u2.end ? u1.end : u2.end;
  if (end <= start) return false;
  final shorterUs = (u1.duration <= u2.duration ? u1.duration : u2.duration).inMicroseconds;
  if (shorterUs <= 0) return false;
  return (end - start).inMicroseconds / shorterUs > maxOverlapFraction;
}

/// 两个候选解的比较：总字数 → 句数（多者胜，保句级边界）→ 覆盖时长。
/// 逐项相等时保留先到者（确定性）。
_Solution _betterOf(_Solution a, _Solution b) {
  if (a.chars != b.chars) return a.chars > b.chars ? a : b;
  if (a.entries.length != b.entries.length) {
    return a.entries.length > b.entries.length ? a : b;
  }
  if (a.coverageUs != b.coverageUs) return a.coverageUs > b.coverageUs ? a : b;
  return a;
}

/// 一个候选解：选中的句子集合及其（字数、覆盖时长）度量。
///
/// 加法合成满足最优子结构：两个不冲突子集的并集度量 = 各度量之和
/// （覆盖时长 = 各句时长和，因为选中的句子互不重叠）。
final class _Solution {
  const _Solution.nil()
    : entries = const [],
      chars = 0,
      coverageUs = 0;

  static const _Solution empty = _Solution.nil();

  final List<_Entry> entries;
  final int chars;
  final int coverageUs;

  _Solution operator +(_Single single) => _Solution._(
    entries: [...entries, single.entry],
    chars: chars + single.entry.chars,
    coverageUs: coverageUs + single.entry.utterance.duration.inMicroseconds,
  );

  const _Solution._({
    required this.entries,
    required this.chars,
    required this.coverageUs,
  });
}

final class _Single {
  const _Single(this.entry);

  final _Entry entry;
}

final class _Entry {
  const _Entry({required this.utterance, required this.chars});

  final Utterance utterance;
  final int chars;
}
