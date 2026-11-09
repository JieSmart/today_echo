/// 连续记录提醒调度器测试：到点检查（今天无录音且开着 → 通知一次）、
/// 今天有录音 / 设置关不通知、启动补查口径、每日重排。fake_async 驱动
/// package:clock，与 SummaryScheduler 的测试模式一致。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/services/streak_reminder_scheduler.dart';

/// 记录通知的假 Notifier。
final class RecordingNotifier implements Notifier {
  final shown = <(String, String)>[];

  @override
  Future<void> show({required String title, required String body, String? payload}) async {
    shown.add((title, body));
  }
}

/// 固定设置的加载器。
Future<AppSettings> _settingsOf({bool reminder = true}) async =>
    AppSettings(streakReminderEnabled: reminder);

Recording _rec(DateTime day) => Recording(
  id: Recording.idFor(day),
  startedAt: day,
  duration: const Duration(minutes: 1),
  rawPath: '/${day.toIso8601String()}.wav',
);

/// 内存录音仓储（只用到 upsert / recordedDaysOfMonth，其余最小实现）。
final class MemoryRecordings implements RecordingRepository {
  final _byId = <String, Recording>{};

  @override
  Future<void> upsert(Recording recording) async => _byId[recording.id] = recording;

  @override
  Future<Set<DateTime>> recordedDaysOfMonth(int year, int month) async => {
    for (final recording in _byId.values)
      if (recording.startedAt.year == year && recording.startedAt.month == month)
        DateTime(recording.startedAt.year, recording.startedAt.month, recording.startedAt.day),
  };

  @override
  Future<Recording?> byId(String id) async => _byId[id];

  @override
  Future<List<Recording>> byDay(DateTime day) async => _byId.values
      .where(
        (r) =>
            r.startedAt.year == day.year &&
            r.startedAt.month == day.month &&
            r.startedAt.day == day.day,
      )
      .toList();

  @override
  Future<List<Recording>> all() async => _byId.values.toList();

  @override
  Future<List<Recording>> pending() async => const [];

  @override
  Future<List<Recording>> byTriage(Set<TriageStatus> statuses) async =>
      _byId.values.where((r) => statuses.contains(r.triage)).toList();

  @override
  Future<List<Recording>> expiredTrash() async => const [];

  @override
  Stream<List<Recording>> watchDay(DateTime day) => const Stream.empty();

  @override
  Stream<List<Recording>> watchTriage(Set<TriageStatus> statuses) => const Stream.empty();

  @override
  Future<void> delete(String id) async => _byId.remove(id);
}

StreakReminderScheduler _scheduler(
  RecordingRepository recordings,
  RecordingNotifier notifier,
  FakeAsync async, {
  bool reminder = true,
}) {
  final scheduler = StreakReminderScheduler(
    loadSettings: () => _settingsOf(reminder: reminder),
    recordings: recordings,
    notifier: notifier,
    reminderTitle: '今日回响',
    reminderBody: (streak) => '今天还没有录音，连续记录 $streak 天要保持吗？',
  );
  unawaited(scheduler.start());
  async.flushMicrotasks();
  return scheduler;
}

void main() {
  test('到点：今天无录音且设置开 → 通知一次（N 为从昨天往前数的值）', () {
    FakeAsync(initialTime: DateTime(2026, 11, 9, 20)).run((async) {
      final recordings = MemoryRecordings();
      // 昨天与前天有录音：今天没有 → 提醒文案里的 N = 2。
      unawaited(recordings.upsert(_rec(DateTime(2026, 11, 7))));
      unawaited(recordings.upsert(_rec(DateTime(2026, 11, 8))));
      final notifier = RecordingNotifier();
      final scheduler = _scheduler(recordings, notifier, async);

      // 20:00 → 21:30（1.5 小时后）触发。
      async.elapse(const Duration(minutes: 90));
      async.flushMicrotasks();
      expect(notifier.shown, hasLength(1));
      expect(notifier.shown.single, ('今日回响', '今天还没有录音，连续记录 2 天要保持吗？'));

      // 同一天不再重复（次日 21:30 前保持安静）。
      async.elapse(const Duration(hours: 2));
      async.flushMicrotasks();
      expect(notifier.shown, hasLength(1));
      scheduler.stop();
    });
  });

  test('到点：今天已有录音 → 不通知', () {
    FakeAsync(initialTime: DateTime(2026, 11, 9, 20)).run((async) {
      final recordings = MemoryRecordings();
      unawaited(recordings.upsert(_rec(DateTime(2026, 11, 9, 9))));
      final notifier = RecordingNotifier();
      final scheduler = _scheduler(recordings, notifier, async);

      async.elapse(const Duration(minutes: 90));
      async.flushMicrotasks();
      expect(notifier.shown, isEmpty);
      scheduler.stop();
    });
  });

  test('到点：设置关 → 不通知（即使今天没有录音）', () {
    FakeAsync(initialTime: DateTime(2026, 11, 9, 20)).run((async) {
      final recordings = MemoryRecordings();
      final notifier = RecordingNotifier();
      final scheduler = _scheduler(recordings, notifier, async, reminder: false);

      async.elapse(const Duration(minutes: 90));
      async.flushMicrotasks();
      expect(notifier.shown, isEmpty);
      scheduler.stop();
    });
  });

  test('启动补查：今天 21:30 已过且无录音 → 启动即通知', () {
    FakeAsync(initialTime: DateTime(2026, 11, 9, 22)).run((async) {
      final recordings = MemoryRecordings();
      final notifier = RecordingNotifier();
      final scheduler = _scheduler(recordings, notifier, async);

      expect(notifier.shown, hasLength(1));
      // 正文里的 N：没有任何录音时为 0。
      expect(notifier.shown.single.$2, '今天还没有录音，连续记录 0 天要保持吗？');
      scheduler.stop();
    });
  });

  test('启动补查：21:30 未到不立即查（早上启动不打扰）', () {
    FakeAsync(initialTime: DateTime(2026, 11, 9, 9)).run((async) {
      final recordings = MemoryRecordings();
      final notifier = RecordingNotifier();
      final scheduler = _scheduler(recordings, notifier, async);

      expect(notifier.shown, isEmpty);
      scheduler.stop();
    });
  });

  test('每日重排：第二天到点再次检查', () {
    FakeAsync(initialTime: DateTime(2026, 11, 9, 22)).run((async) {
      final recordings = MemoryRecordings();
      final notifier = RecordingNotifier();
      final scheduler = _scheduler(recordings, notifier, async);
      expect(notifier.shown, hasLength(1));

      // 到次日 21:30（22:00 起 23.5 小时后）再触发一次。
      async.elapse(const Duration(hours: 23, minutes: 30));
      async.flushMicrotasks();
      expect(notifier.shown, hasLength(2));
      scheduler.stop();
    });
  });

  test('stop 后不再触发', () {
    FakeAsync(initialTime: DateTime(2026, 11, 9, 20)).run((async) {
      final recordings = MemoryRecordings();
      final notifier = RecordingNotifier();
      final scheduler = _scheduler(recordings, notifier, async);

      scheduler.stop();
      async.elapse(const Duration(days: 2));
      async.flushMicrotasks();
      expect(notifier.shown, isEmpty);
    });
  });

  test('仓储抛错经 onError 观测，不外抛', () {
    FakeAsync(initialTime: DateTime(2026, 11, 9, 22)).run((async) {
      final recordings = _ThrowingRepository();
      final notifier = RecordingNotifier();
      Object? caught;
      final scheduler = StreakReminderScheduler(
        loadSettings: _settingsOf,
        recordings: recordings,
        notifier: notifier,
        reminderTitle: '今日回响',
        reminderBody: (streak) => '$streak',
        onError: (error, _) => caught = error,
      );
      unawaited(scheduler.start());
      async.flushMicrotasks();

      expect(caught, isStateError);
      expect(notifier.shown, isEmpty);
      scheduler.stop();
    });
  });
}

/// recordedDaysOfMonth 抛错的仓储（模拟读库失败）。
final class _ThrowingRepository implements RecordingRepository {
  @override
  Future<Set<DateTime>> recordedDaysOfMonth(int year, int month) async => throw StateError('db');

  @override
  Future<void> upsert(Recording recording) async {}

  @override
  Future<Recording?> byId(String id) async => null;

  @override
  Future<List<Recording>> byDay(DateTime day) async => [];

  @override
  Future<List<Recording>> all() async => [];

  @override
  Future<List<Recording>> pending() async => [];

  @override
  Future<List<Recording>> byTriage(Set<TriageStatus> statuses) async => [];

  @override
  Future<List<Recording>> expiredTrash() async => [];

  @override
  Stream<List<Recording>> watchDay(DateTime day) => const Stream.empty();

  @override
  Stream<List<Recording>> watchTriage(Set<TriageStatus> statuses) => const Stream.empty();

  @override
  Future<void> delete(String id) async {}
}
