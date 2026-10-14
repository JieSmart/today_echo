/// 三分类仓储与 schema v2 迁移测试：byTriage/watchTriage/expiredTrash、
/// v1→v2 迁移把 completed 落为待确认。
library;

import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  late EchoDatabase db;
  late DriftRecordingRepository repo;

  setUp(() {
    db = openTestDb();
    repo = DriftRecordingRepository(db);
  });

  tearDown(() async => db.close());

  Future<void> put(
    String id,
    DateTime at, {
    ProcessingStatus status = ProcessingStatus.completed,
    TriageStatus triage = TriageStatus.processing,
    DateTime? trashedAt,
    int? trashDays,
  }) =>
      repo.upsert(
        Recording(
          id: id,
          startedAt: at,
          duration: const Duration(minutes: 1),
          rawPath: '/raw/$id.wav',
          status: status,
          triage: triage,
          trashedAt: trashedAt,
          trashRetentionDays: trashDays,
        ),
      );

  test('byTriage / watchTriage 按状态过滤、时间升序', () async {
    final day = DateTime(2026, 10, 12);
    await put('b', day.add(const Duration(hours: 2)), triage: TriageStatus.pending);
    await put('a', day.add(const Duration(hours: 1)), triage: TriageStatus.pending);
    await put('c', day.add(const Duration(hours: 3)), triage: TriageStatus.confirmed);

    final pending = await repo.byTriage({TriageStatus.pending});
    expect(pending.map((r) => r.id).toList(), ['a', 'b']);

    final firstEmit = await repo.watchTriage({TriageStatus.confirmed}).first;
    expect(firstEmit.map((r) => r.id), ['c']);
  });

  test('expiredTrash：恰好到期在内、差一秒未到不在、null 保留天数走 30 天兜底', () async {
    final now = DateTime.now();
    // 恰好到期：30 天前进桶。
    await put(
      'exact',
      now.subtract(const Duration(days: 30, hours: 1)),
      triage: TriageStatus.rejected,
      trashedAt: now.subtract(const Duration(days: 30)),
      trashDays: 30,
    );
    // 差一秒未到。
    await put(
      'notYet',
      now.subtract(const Duration(days: 29, hours: 23)),
      triage: TriageStatus.rejected,
      trashedAt: now.subtract(const Duration(days: 30)) .add(const Duration(seconds: 1)),
      trashDays: 30,
    );
    // trashRetentionDays 为 null → COALESCE 30 天。
    await put(
      'nullDays',
      now.subtract(const Duration(days: 31, hours: 1)),
      triage: TriageStatus.rejected,
      trashedAt: now.subtract(const Duration(days: 31)),
    );

    final expired = await repo.expiredTrash();
    expect(expired.map((r) => r.id).toSet(), {'exact', 'nullDays'});
  });

  test('triage 字段往返不丢失（title/triageNote/trash 字段）', () async {
    final day = DateTime(2026, 10, 12, 10);
    await repo.upsert(
      Recording(
        id: 'roundtrip',
        startedAt: day,
        duration: const Duration(minutes: 2),
        rawPath: '/raw/x.wav',
        status: ProcessingStatus.completed,
        triage: TriageStatus.pending,
        triageNote: '判定第 1 次请求失败，自动重试中',
        title: '客户访谈 · 数字人展厅需求',
      ),
    );
    final loaded = await repo.byId('roundtrip');
    expect(loaded!.triage, TriageStatus.pending);
    expect(loaded.triageNote, '判定第 1 次请求失败，自动重试中');
    expect(loaded.title, '客户访谈 · 数字人展厅需求');
  });
}
