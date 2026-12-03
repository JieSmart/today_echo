/// 连续记录天数：纯函数计算、当晚提醒判定与仓储取数。
///
/// 口径：某天「有记录」= 该天存在至少一段录音（[RecordingRepository.recordedDaysOfMonth]
/// 的口径，只看 startedAt，不含已彻底删除的）。「今天还没录」不重置计数——今天
/// 还没过完；连续天数从今天往前数，今天无录音则从昨天往前数。
///
/// 纯函数输入是「已记录天集合」（跨月时把多个月的集合并起来）；仓储版
/// [computeRecordingStreak] 按月取集合并批，供首页显示与当晚提醒共用。
library;

import 'package:echo_logging/echo_logging.dart';

import '../contracts/storage.dart';

/// 从「今天」往前数连续有记录的天数。
///
/// [recordedDays] 是已记录天集合（自然日，不含时分秒），合批传入即可（跨月时把
/// 多个月的集合并起来）；[today] 是当前自然日。今天没录不算断（今天还没过完），
/// 从昨天起算——今天与昨天都没有时结果为 0。
int recordingStreakDays(Set<DateTime> recordedDays, DateTime today) {
  final dateOnly = {for (final day in recordedDays) DateTime(day.year, day.month, day.day)};
  var cursor = DateTime(today.year, today.month, today.day);
  if (!dateOnly.contains(cursor)) {
    // 今天还没录：今天还没结束不算断，从昨天起算。
    cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
  }
  var streak = 0;
  while (dateOnly.contains(cursor)) {
    streak++;
    cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
  }
  return streak;
}

/// 当晚无录音温和提醒的判定：到点后今天还没有任何录音、且用户开着提醒时为 true。
///
/// [recordedDays] 同 [recordingStreakDays]（按自然日归一后再比对）；[now] 当前
/// 时刻；[reminderEnabled] 是设置 `streakReminderEnabled` 的当前值。时间点
/// （21:30）由调用方的调度器持有，这里只回答「此刻该不该提醒」。
bool shouldRemindStreak({
  required Set<DateTime> recordedDays,
  required DateTime now,
  required bool reminderEnabled,
}) {
  if (!reminderEnabled) {
    return false;
  }
  final today = DateTime(now.year, now.month, now.day);
  final dateOnly = {for (final day in recordedDays) DateTime(day.year, day.month, day.day)};
  return !dateOnly.contains(today);
}

/// 下一次提醒检查时刻：本地时区每天 [hour]:[minute]，今天已过（含正好等于）取明天。
///
/// 与已删除的自动总结调度器 `nextRunAfter` 同口径（提醒调度在 app 层，
/// 这里给纯计算供其复用与测试）。
DateTime nextStreakCheckAfter(DateTime now, int hour, int minute) {
  var candidate = DateTime(now.year, now.month, now.day, hour, minute);
  if (!candidate.isAfter(now)) {
    candidate = candidate.add(const Duration(days: 1));
  }
  return candidate;
}

/// 从仓储按月取集合计算连续天数（[recordingStreakDays] 的仓储版）。
///
/// 从 [today] 所在月开始逐月往前并批（`recordedDaysOfMonth` 按月 SQL 聚合，
/// 不拉全表）。关键边界：每月 1 号当天没录音时，链起点「昨天」落在上个月
/// ——必须把上个月也取进来才能续算（[recordingStreakDays] 拿到全集合后
/// 自己会从昨天起算）。循环直到「链最早日不是已取最早月的 1 号」（断档
/// 落在已取范围内）或取满 24 个月防呆上限。
Future<int> computeRecordingStreak(RecordingRepository recordings, DateTime today) async {
  final watch = Stopwatch()..start();
  final date = DateTime(today.year, today.month, today.day);
  final days = <DateTime>{};
  // 链起点是今天（有录）或昨天（没录）；月初没录时链起点落在上个月，
  // 所以起始月取「今天所在月」与「昨天所在月」里较早的那个——一次确定，
  // 之后不再随已取数据变化，避免链断时无限往前翻月。
  final yesterday = DateTime(date.year, date.month, date.day - 1);
  // 昨天所在月 ≤ 今天所在月；月初当天两者不同，起始月即上月。
  final startMonth = DateTime(yesterday.year, yesterday.month);
  var month = DateTime(date.year, date.month);
  var monthsFetched = 0;
  for (var i = 0; i < 24; i++) {
    days.addAll(await recordings.recordedDaysOfMonth(month.year, month.month));
    monthsFetched++;
    if (month.isAfter(startMonth)) {
      // 起始月还没取到（只可能是月初没录的跨月情形），继续往前取。
      month = DateTime(month.year, month.month - 1);
      continue;
    }
    final streak = recordingStreakDays(days, date);
    if (streak == 0 || !_chainTouchesMonthStart(days, date, month)) {
      EchoLog.verbose(
        EchoTag.recorder,
        '连续记录天数计算完成（$streak 天，取 $monthsFetched 个月、${days.length} 个记录日，'
        '耗时 ${watch.elapsedMilliseconds}ms）',
      );
      return streak;
    }
    month = DateTime(month.year, month.month - 1);
  }
  final streak = recordingStreakDays(days, date);
  EchoLog.verbose(
    EchoTag.recorder,
    '连续记录天数计算完成（$streak 天，触及 24 个月防呆上限，${days.length} 个记录日，'
    '耗时 ${watch.elapsedMilliseconds}ms）',
  );
  return streak;
}

/// 链的最早一天是否正好顶到 [earliestMonth] 的 1 号（顶到了就还得往前取月）。
bool _chainTouchesMonthStart(Set<DateTime> days, DateTime today, DateTime earliestMonth) {
  final todayDate = DateTime(today.year, today.month, today.day);
  final start = days.contains(todayDate)
      ? todayDate
      : DateTime(today.year, today.month, today.day - 1);
  final streak = recordingStreakDays(days, today);
  if (streak == 0) {
    return false;
  }
  final earliest = DateTime(start.year, start.month, start.day - (streak - 1));
  return earliest.year == earliestMonth.year &&
      earliest.month == earliestMonth.month &&
      earliest.day == 1;
}
