/// 保留策略测试：planRetention 的边界天数（29/30/31 与 90/91 天、路径已清空、只有降噪）、
/// RetentionCleaner 的删除与路径回写、删除失败的处理。
library;

import 'package:clock/clock.dart';
import 'package:echo_core/echo_core.dart';
import 'package:test/test.dart';

import 'fakes.dart';

final _now = DateTime(2026, 10, 12, 12);

Recording _rec(String id, int ageDays, {String? rawPath, String? denoisedPath}) => Recording(
  id: id,
  startedAt: _now.subtract(Duration(days: ageDays)),
  duration: const Duration(minutes: 1),
  rawPath: rawPath ?? '/raw/$id.wav',
  denoisedPath: denoisedPath,
);

void main() {
  group('planRetention', () {
    test('29 天保留、恰好 30 天保留、31 天删除原始', () {
      final plan = planRetention(
        recordings: [_rec('r29', 29), _rec('r30', 30), _rec('r31', 31)],
        now: _now,
        rawRetentionDays: 30,
        denoisedRetentionDays: 90,
      );
      expect(plan.entries, hasLength(1));
      expect(plan.entries.single.recording.id, 'r31');
      expect(plan.entries.single.rawPathToDelete, '/raw/r31.wav');
      expect(plan.entries.single.denoisedPathToDelete, isNull);
    });

    test('恰好 90 天保留降噪、91 天删除降噪；原始按 30 天各自删除', () {
      final plan = planRetention(
        recordings: [
          _rec('r90', 90, denoisedPath: '/d/r90.wav'),
          _rec('r91', 91, denoisedPath: '/d/r91.wav'),
        ],
        now: _now,
        rawRetentionDays: 30,
        denoisedRetentionDays: 90,
      );
      final byId = {for (final entry in plan.entries) entry.recording.id: entry};
      expect(byId['r90']!.rawPathToDelete, '/raw/r90.wav'); // 原始 90 天前，早已到期
      expect(byId['r90']!.denoisedPathToDelete, isNull); // 降噪恰好 90 天，保留
      expect(byId['r91']!.rawPathToDelete, '/raw/r91.wav');
      expect(byId['r91']!.denoisedPathToDelete, '/d/r91.wav');
    });

    test('原始路径已清空的片段不再删除原始，只处理降噪', () {
      final plan = planRetention(
        recordings: [_rec('old', 100, rawPath: '', denoisedPath: '/d/old.wav')],
        now: _now,
        rawRetentionDays: 30,
        denoisedRetentionDays: 90,
      );
      expect(plan.entries, hasLength(1));
      expect(plan.entries.single.rawPathToDelete, isNull);
      expect(plan.entries.single.denoisedPathToDelete, '/d/old.wav');
    });

    test('从未降噪（denoisedPath 为 null）的片段只删原始', () {
      final plan = planRetention(
        recordings: [_rec('old', 100)],
        now: _now,
        rawRetentionDays: 30,
        denoisedRetentionDays: 90,
      );
      expect(plan.entries.single.rawPathToDelete, '/raw/old.wav');
      expect(plan.entries.single.denoisedPathToDelete, isNull);
    });

    test('全部路径已清理的老片段不进入计划', () {
      final plan = planRetention(
        recordings: [_rec('old', 100, rawPath: '', denoisedPath: '')],
        now: _now,
        rawRetentionDays: 30,
        denoisedRetentionDays: 90,
      );
      expect(plan.entries, isEmpty);
    });
  });

  group('RetentionCleaner', () {
    test('删除到期文件并把 Recording 的路径清空', () async {
      final repo = MemoryRecordingRepository();
      final recording = _rec('r91', 91, denoisedPath: '/d/r91.wav');
      await repo.upsert(recording);
      final deleter = FakeFileDeleter();
      final cleaner = RetentionCleaner(recordings: repo, fileDeleter: deleter);

      await withClock(Clock.fixed(_now), () async {
        final report = await cleaner.clean(settings: const AppSettings());
        expect(report.deletedRawFiles, 1);
        expect(report.deletedDenoisedFiles, 1);
        expect(report.failedPaths, isEmpty);
      });

      expect(deleter.deleted, ['/raw/r91.wav', '/d/r91.wav']);
      final updated = (await repo.byId('r91'))!;
      expect(updated.rawPath, '');
      expect(updated.denoisedPath, '');
      // 文字稿不受影响：仓库仍在，状态不变。
      expect(updated.status, ProcessingStatus.recorded);
    });

    test('删除失败时不清空对应路径并计入 failedPaths', () async {
      final repo = MemoryRecordingRepository();
      await repo.upsert(_rec('r91', 91, denoisedPath: '/d/r91.wav'));
      final deleter = FakeFileDeleter()
        ..errorFor = (path) => path == '/raw/r91.wav' ? 'locked' : null;
      final cleaner = RetentionCleaner(recordings: repo, fileDeleter: deleter);

      await withClock(Clock.fixed(_now), () async {
        final report = await cleaner.clean(settings: const AppSettings());
        expect(report.deletedRawFiles, 0);
        expect(report.deletedDenoisedFiles, 1);
        expect(report.failedPaths, ['/raw/r91.wav']);
      });

      final updated = (await repo.byId('r91'))!;
      expect(updated.rawPath, '/raw/r91.wav');
      expect(updated.denoisedPath, '');
    });

    test('未到期的片段不触碰', () async {
      final repo = MemoryRecordingRepository();
      await repo.upsert(_rec('fresh', 1, denoisedPath: '/d/fresh.wav'));
      final deleter = FakeFileDeleter();
      final cleaner = RetentionCleaner(recordings: repo, fileDeleter: deleter);
      await withClock(Clock.fixed(_now), () async {
        final report = await cleaner.clean(settings: const AppSettings());
        expect(report.deletedRawFiles, 0);
        expect(report.deletedDenoisedFiles, 0);
      });
      expect(deleter.deleted, isEmpty);
      expect((await repo.byId('fresh'))!.rawPath, '/raw/fresh.wav');
    });
  });
}
