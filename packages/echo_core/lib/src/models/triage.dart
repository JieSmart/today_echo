/// 任务意义三分类：每段录完后由大模型判定 + 用户确认的归置状态。
///
/// 流转（产品 2026-10-13 定稿）：
/// - 判定「不是正事」→ [rejected]（进「最近删除」，默认保留 30 天、可调 1–90 天，
///   到期连文字带音频彻底删除；期间可恢复回 [pending]）；
/// - 判定「疑似正事」→ [pending]（「待确认」，等用户确认，不确认不参与总结）；
/// - 判定「肯定是正事」→ [confirmed]（参与用户点击「总结」时的总结）；
/// - 判定失败：自动重试，未定论前按 [pending] 暂存（宁可慢一步，也不误删）。
///
/// 用户可反悔：[confirmed] 可改回 [pending] 或 [rejected]；
/// [pending] 确认后按 [confirmed] 对待。总结只收 [confirmed]。
library;

import 'package:clock/clock.dart';

/// 一段录音的归置状态（三分类 + 处理中 + 最近删除）。
enum TriageStatus {
  /// 尚在处理链路中（降噪/转写/说话人分离/判定未完成），还没有三分类结论。
  processing,

  /// 待确认：判定为「疑似正事」或判定失败暂存，等用户确认。
  pending,

  /// 已确认为正事：参与总结。
  confirmed,

  /// 判定「不是正事」（或用户改判）→ 最近删除，到期彻底删除。
  rejected,
}

/// 大模型对一段文字稿的任务意义判定结论。
enum TriageVerdict {
  /// 肯定是正事。
  yes,

  /// 疑似正事（不确定，需要用户确认）。
  maybe,

  /// 不是正事。
  no,

  /// 判定失败（网络/解析错误等），未定论。
  unknown;

  /// 判定结论映射到归置状态；未定论按「疑似」暂存。
  TriageStatus get status => switch (this) {
        TriageVerdict.yes => TriageStatus.confirmed,
        TriageVerdict.maybe || TriageVerdict.unknown => TriageStatus.pending,
        TriageVerdict.no => TriageStatus.rejected,
      };
}

/// 「最近删除」的到期信息。
final class TrashSchedule {
  const TrashSchedule({required this.trashedAt, required this.retentionDays});

  /// 进入最近删除的时刻。
  final DateTime trashedAt;

  /// 保留天数（1–90）。
  final int retentionDays;

  /// 到期时刻；超过即连文字带音频彻底删除。
  DateTime get expiresAt => trashedAt.add(Duration(days: retentionDays));

  /// 还剩多少天彻底删除（不足一天按一天算；到期为 0）。
  int get daysLeft => daysLeftAt(clock.now());

  /// [daysLeft] 的可注入时刻版本（测试用）。
  int daysLeftAt(DateTime now) {
    final diff = expiresAt.difference(now);
    if (diff.isNegative) return 0;
    // 只要还剩一秒就算一天，进度条与文案都按「N 天后彻底删除」。
    return (diff.inSeconds / Duration.secondsPerDay).ceil();
  }

  /// 剩余比例（0..1，用于倒计时进度条）。
  double get fractionLeft => fractionLeftAt(clock.now());

  /// [fractionLeft] 的可注入时刻版本（测试用）。
  double fractionLeftAt(DateTime now) {
    final total = retentionDays * Duration.millisecondsPerDay;
    final elapsed = now.difference(trashedAt).inMilliseconds;
    if (total <= 0) return 0;
    final v = 1 - elapsed / total;
    return v.clamp(0.0, 1.0);
  }
}
