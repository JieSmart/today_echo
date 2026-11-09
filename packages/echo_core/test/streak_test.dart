/// 连续记录天数纯函数测试：口径（今天没录不重置）、跨月、断档归零、
/// 闰月跨年边界，与当晚提醒判定（今天有录音不提醒 / 设置关不提醒 /
/// 时间点计算）、仓储版按月取数。
library;

import 'package:echo_core/echo_core.dart';
import 'package:test/test.dart';

import 'fakes.dart';

void main() {
  group('recordingStreakDays', () {
    test('今天有录音：从今天往前数', () {
      final days = {DateTime(2026, 11, 9), DateTime(2026, 11, 8), DateTime(2026, 11, 7)};
      expect(recordingStreakDays(days, DateTime(2026, 11, 9)), 3);
    });

    test('今天没有录音：今天还没结束不算断，从昨天起算', () {
      final days = {DateTime(2026, 11, 8), DateTime(2026, 11, 7), DateTime(2026, 11, 6)};
      expect(recordingStreakDays(days, DateTime(2026, 11, 9)), 3);
    });

    test('今天与昨天都没有：归零', () {
      final days = {DateTime(2026, 11, 5), DateTime(2026, 11, 4)};
      expect(recordingStreakDays(days, DateTime(2026, 11, 9)), 0);
    });

    test('空集合：归零', () {
      expect(recordingStreakDays(const {}, DateTime(2026, 11, 9)), 0);
    });

    test('中间断档归零：只数到断档前', () {
      final days = {
        DateTime(2026, 11, 9),
        DateTime(2026, 11, 8),
        // 11-07 断档。
        DateTime(2026, 11, 6),
        DateTime(2026, 11, 5),
      };
      expect(recordingStreakDays(days, DateTime(2026, 11, 9)), 2);
    });

    test('跨月连续：10 月末到 11 月初不断', () {
      final days = {DateTime(2026, 10, 31), DateTime(2026, 11, 1), DateTime(2026, 11, 2)};
      expect(recordingStreakDays(days, DateTime(2026, 11, 2)), 3);
    });

    test('跨月连续但今天没录：从昨天起算仍跨月', () {
      final days = {DateTime(2026, 10, 31), DateTime(2026, 11, 1)};
      expect(recordingStreakDays(days, DateTime(2026, 11, 2)), 2);
    });

    test('闰月跨年边界：2 月 29 日到 3 月 1 日连续（2028 闰年）', () {
      final days = {DateTime(2028, 2, 28), DateTime(2028, 2, 29), DateTime(2028, 3, 1)};
      expect(recordingStreakDays(days, DateTime(2028, 3, 1)), 3);
    });

    test('平年 2 月末到 3 月初连续（2027 无 2/29）', () {
      final days = {DateTime(2027, 2, 27), DateTime(2027, 2, 28), DateTime(2027, 3, 1)};
      expect(recordingStreakDays(days, DateTime(2027, 3, 1)), 3);
    });

    test('跨年边界：12 月 31 日到次年 1 月 1 日连续', () {
      final days = {DateTime(2026, 12, 31), DateTime(2027, 1, 1)};
      expect(recordingStreakDays(days, DateTime(2027, 1, 1)), 2);
    });

    test('超长链不会死循环（集合只含 30 天）', () {
      final days = {for (var i = 0; i < 30; i++) DateTime(2026, 11, 9).subtract(Duration(days: i))};
      expect(recordingStreakDays(days, DateTime(2026, 11, 9)), 30);
    });

    test('集合带时分秒也能命中（按自然日归一）', () {
      final days = {DateTime(2026, 11, 9, 14, 30), DateTime(2026, 11, 8, 9)};
      expect(recordingStreakDays(days, DateTime(2026, 11, 9, 21, 45)), 2);
    });

    test('只录了一天：今天有则 1，昨天有今天无也是 1', () {
      expect(recordingStreakDays({DateTime(2026, 11, 9)}, DateTime(2026, 11, 9)), 1);
      expect(recordingStreakDays({DateTime(2026, 11, 8)}, DateTime(2026, 11, 9)), 1);
    });
  });

  group('shouldRemindStreak', () {
    test('今天有录音：不提醒', () {
      expect(
        shouldRemindStreak(
          recordedDays: {DateTime(2026, 11, 9)},
          now: DateTime(2026, 11, 9, 21, 30),
          reminderEnabled: true,
        ),
        isFalse,
      );
    });

    test('今天没有录音且设置开：提醒', () {
      expect(
        shouldRemindStreak(
          recordedDays: {DateTime(2026, 11, 8)},
          now: DateTime(2026, 11, 9, 21, 30),
          reminderEnabled: true,
        ),
        isTrue,
      );
    });

    test('设置关：不提醒（即使今天没有录音）', () {
      expect(
        shouldRemindStreak(
          recordedDays: {DateTime(2026, 11, 8)},
          now: DateTime(2026, 11, 9, 21, 30),
          reminderEnabled: false,
        ),
        isFalse,
      );
    });

    test('now 带时分秒也按自然日判定', () {
      expect(
        shouldRemindStreak(
          recordedDays: {DateTime(2026, 11, 9, 8, 5)},
          now: DateTime(2026, 11, 9, 21, 30),
          reminderEnabled: true,
        ),
        isFalse,
      );
    });
  });

  group('nextStreakCheckAfter', () {
    test('今天的时间点未到 → 今天', () {
      expect(
        nextStreakCheckAfter(DateTime(2026, 11, 9, 20), 21, 30),
        DateTime(2026, 11, 9, 21, 30),
      );
    });

    test('今天的时间点已过 → 明天', () {
      expect(
        nextStreakCheckAfter(DateTime(2026, 11, 9, 22), 21, 30),
        DateTime(2026, 11, 10, 21, 30),
      );
    });

    test('正好等于当前时刻 → 明天（不重复触发）', () {
      expect(
        nextStreakCheckAfter(DateTime(2026, 11, 9, 21, 30), 21, 30),
        DateTime(2026, 11, 10, 21, 30),
      );
    });

    test('跨月与跨年', () {
      expect(
        nextStreakCheckAfter(DateTime(2026, 11, 30, 23), 21, 30),
        DateTime(2026, 12, 1, 21, 30),
      );
      expect(
        nextStreakCheckAfter(DateTime(2026, 12, 31, 23), 21, 30),
        DateTime(2027, 1, 1, 21, 30),
      );
    });
  });

  group('computeRecordingStreak（仓储按月并批）', () {
    Recording rec(DateTime day) => Recording(
      id: Recording.idFor(day),
      startedAt: day,
      duration: const Duration(minutes: 1),
      rawPath: '/${day.toIso8601String()}.wav',
    );

    test('链在当月内断档：只取一个月', () async {
      final repo = MemoryRecordingRepository();
      final today = DateTime(2026, 11, 9);
      await repo.upsert(rec(today));
      expect(await computeRecordingStreak(repo, today), 1);
    });

    test('链顶到 1 号：继续往前取月（跨月连续）', () async {
      final repo = MemoryRecordingRepository();
      // 11-01、11-02、10-31：链从 11-02（今天）跨到 10-31。
      for (final day in [DateTime(2026, 10, 31), DateTime(2026, 11, 1), DateTime(2026, 11, 2)]) {
        await repo.upsert(rec(day));
      }
      expect(await computeRecordingStreak(repo, DateTime(2026, 11, 2)), 3);
    });

    test('跨年整月连续（1 月顶到 1 号继续取上年 12 月）', () async {
      final repo = MemoryRecordingRepository();
      for (final day in [DateTime(2026, 12, 31), DateTime(2027, 1, 1), DateTime(2027, 1, 2)]) {
        await repo.upsert(rec(day));
      }
      expect(await computeRecordingStreak(repo, DateTime(2027, 1, 2)), 3);
    });

    test('今天没录从昨天起算（仓储口径同纯函数）', () async {
      final repo = MemoryRecordingRepository();
      for (final day in [DateTime(2026, 10, 30), DateTime(2026, 10, 31), DateTime(2026, 11, 1)]) {
        await repo.upsert(rec(day));
      }
      // 今天 11-02 无录音：从 11-01 往前数，10-30 断档前共 3 天。
      expect(await computeRecordingStreak(repo, DateTime(2026, 11, 2)), 3);
    });

    test('月初当天没录：链起点在上月，仍要取上月数据续算（回归）', () async {
      final repo = MemoryRecordingRepository();
      // 今天 11-01 无录音；上月 10-29/30/31 连续 3 天。
      for (final day in [DateTime(2026, 10, 29), DateTime(2026, 10, 30), DateTime(2026, 10, 31)]) {
        await repo.upsert(rec(day));
      }
      expect(await computeRecordingStreak(repo, DateTime(2026, 11, 1)), 3);
    });

    test('月初当天没录且上月也空：0（不无限往前翻月）', () async {
      final repo = MemoryRecordingRepository();
      expect(await computeRecordingStreak(repo, DateTime(2026, 11, 1)), 0);
    });

    test('空仓储：0', () async {
      expect(await computeRecordingStreak(MemoryRecordingRepository(), DateTime(2026, 11, 9)), 0);
    });
  });
}
