/// `RecordingRepository` 的 drift 实现：录音片段的增删改查与按天监听。
library;

import 'package:drift/drift.dart';
import 'package:echo_core/echo_core.dart';

import '../db/echo_database.dart';

/// 录音片段仓储。时间统一用 Unix 毫秒存储，边界比较都在毫秒整数上进行。
///
/// `select` / `into` / `delete` 均显式给出类型参数：根分析配置开启了
/// strict-inference，drift 的泛型签名在此配置下无法推断。
class DriftRecordingRepository implements RecordingRepository {
  /// 绑定数据库实例。
  DriftRecordingRepository(this._db);

  final EchoDatabase _db;

  Recording _map(RecordingRow row) => Recording(
    id: row.id,
    startedAt: DateTime.fromMillisecondsSinceEpoch(row.startedAtMs),
    duration: Duration(milliseconds: row.durationMs),
    rawPath: row.rawPath,
    denoisedPath: row.denoisedPath,
    status: row.status,
    error: row.error,
    triage: row.triage,
    triageNote: row.triageNote,
    trashedAt: row.trashedAtMs == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(row.trashedAtMs!),
    trashRetentionDays: row.trashRetentionDays,
    title: row.title,
  );

  RecordingsCompanion _companion(Recording r) => RecordingsCompanion.insert(
    id: r.id,
    startedAtMs: r.startedAt.millisecondsSinceEpoch,
    durationMs: r.duration.inMilliseconds,
    rawPath: r.rawPath,
    denoisedPath: Value(r.denoisedPath),
    status: r.status,
    error: Value(r.error),
    triage: Value(r.triage),
    triageNote: Value(r.triageNote),
    trashedAtMs: Value(r.trashedAt?.millisecondsSinceEpoch),
    trashRetentionDays: Value(r.trashRetentionDays),
    title: Value(r.title),
  );

  /// [day] 本地时区当天的 [00:00, 次日 00:00) 区间（毫秒，闭开转闭闭）。
  (int, int) _dayRange(DateTime day) {
    final start = DateTime(day.year, day.month, day.day);
    // 用日历加一天而非加 24 小时，夏令时切换日也正确。
    final end = DateTime(day.year, day.month, day.day + 1);
    return (start.millisecondsSinceEpoch, end.millisecondsSinceEpoch - 1);
  }

  @override
  Future<void> upsert(Recording recording) async {
    try {
      await _db
          .into<$RecordingsTable, RecordingRow>(_db.recordings)
          .insertOnConflictUpdate(_companion(recording));
    } catch (error, stackTrace) {
      EchoLog.error('数据', '录音片段写入失败：${recording.id}（${recording.status.name}）', error, stackTrace);
      rethrow;
    }
  }

  @override
  Future<Recording?> byId(String id) async {
    final query = _db.select<$RecordingsTable, RecordingRow>(_db.recordings)
      ..where((t) => t.id.equals(id));
    final row = await query.getSingleOrNull();
    return row == null ? null : _map(row);
  }

  @override
  Future<List<Recording>> all() {
    final query = _db.select<$RecordingsTable, RecordingRow>(_db.recordings)
      ..orderBy([(t) => OrderingTerm.asc(t.startedAtMs)]);
    return query.get().then((rows) => rows.map(_map).toList());
  }

  @override
  Future<Set<DateTime>> recordedDaysOfMonth(int year, int month) async {
    // 月级聚合（BACKLOG A2-7）：只取该月区间内的去重开始时刻，不拉全表。
    // 天的归属依赖本地时区，SQLite 内按 ms 折算天会算成 UTC 日（夏令时
    // 切换日出错），所以 SQL 只做区间过滤 + DISTINCT，折成自然日放在 Dart。
    final start = DateTime(year, month);
    final end = DateTime(year, month + 1);
    final rows = await _db
        .customSelect(
          'SELECT DISTINCT started_at_ms FROM $recordingsTableName '
          'WHERE started_at_ms >= ? AND started_at_ms < ?',
          variables: [
            Variable<int>(start.millisecondsSinceEpoch),
            Variable<int>(end.millisecondsSinceEpoch),
          ],
          readsFrom: {_db.recordings},
        )
        .get();
    final days = <DateTime>{};
    for (final row in rows) {
      final at = DateTime.fromMillisecondsSinceEpoch(row.read<int>('started_at_ms'));
      days.add(DateTime(at.year, at.month, at.day));
    }
    return days;
  }

  @override
  Future<List<Recording>> byDay(DateTime day) {
    final (startMs, endMs) = _dayRange(day);
    final query = _db.select<$RecordingsTable, RecordingRow>(_db.recordings)
      ..where((t) => t.startedAtMs.isBetweenValues(startMs, endMs))
      ..orderBy([(t) => OrderingTerm.asc(t.startedAtMs)]);
    return query.get().then((rows) => rows.map(_map).toList());
  }

  @override
  Future<List<Recording>> pending() async {
    final query = _db.select<$RecordingsTable, RecordingRow>(_db.recordings)
      ..where(
        (t) => t.status.isInValues([
          ProcessingStatus.recorded,
          ProcessingStatus.denoised,
          ProcessingStatus.failed,
        ]),
      )
      ..orderBy([(t) => OrderingTerm.asc(t.startedAtMs)]);
    final rows = await query.get();
    EchoLog.debug('数据', '待处理片段查询：${rows.length} 条');
    return rows.map(_map).toList();
  }

  @override
  Future<List<Recording>> byTriage(Set<TriageStatus> statuses) {
    final query = _db.select<$RecordingsTable, RecordingRow>(_db.recordings)
      ..where((t) => t.triage.isInValues(statuses.toList()))
      ..orderBy([(t) => OrderingTerm.asc(t.startedAtMs)]);
    return query.get().then((rows) => rows.map(_map).toList());
  }

  @override
  Future<List<Recording>> expiredTrash() async {
    // 到期 = trashedAtMs + trashRetentionDays 天 ≤ now。
    // SQL 表达式比较（trashRetentionDays 可能为 null，用 COALESCE 兜住）。
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final rows = await _db
        .customSelect(
          'SELECT * FROM $recordingsTableName '
          'WHERE triage = ? '
          'AND trashed_at_ms IS NOT NULL AND '
          'trashed_at_ms + COALESCE(trash_retention_days, 30) * 86400000 <= ? '
          'ORDER BY started_at_ms ASC',
          variables: [Variable<int>(TriageStatus.rejected.index), Variable<int>(nowMs)],
          readsFrom: {_db.recordings},
        )
        .get();
    final recordings = rows.map(_mapFromQueryRow).toList();
    if (recordings.isNotEmpty) {
      EchoLog.debug('数据', '回收站到期片段：${recordings.length} 条待清理');
    }
    return recordings;
  }

  /// 手写 SQL 行 → 领域模型（列名与 drift 生成名一致：snake_case）。
  Recording _mapFromQueryRow(QueryRow row) => Recording(
    id: row.read<String>('id'),
    startedAt: DateTime.fromMillisecondsSinceEpoch(row.read<int>('started_at_ms')),
    duration: Duration(milliseconds: row.read<int>('duration_ms')),
    rawPath: row.read<String>('raw_path'),
    denoisedPath: row.readNullable<String>('denoised_path'),
    status: ProcessingStatus.values[row.read<int>('status')],
    error: row.readNullable<String>('error'),
    triage: TriageStatus.values[row.read<int>('triage')],
    triageNote: row.readNullable<String>('triage_note'),
    trashedAt: row.readNullable<int>('trashed_at_ms') == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(row.read<int>('trashed_at_ms')),
    trashRetentionDays: row.readNullable<int>('trash_retention_days'),
    title: row.readNullable<String>('title'),
  );

  @override
  Stream<List<Recording>> watchDay(DateTime day) {
    final (startMs, endMs) = _dayRange(day);
    final query = _db.select<$RecordingsTable, RecordingRow>(_db.recordings)
      ..where((t) => t.startedAtMs.isBetweenValues(startMs, endMs))
      ..orderBy([(t) => OrderingTerm.asc(t.startedAtMs)]);
    return query.watch().map((rows) => rows.map(_map).toList());
  }

  @override
  Stream<List<Recording>> watchTriage(Set<TriageStatus> statuses) {
    final query = _db.select<$RecordingsTable, RecordingRow>(_db.recordings)
      ..where((t) => t.triage.isInValues(statuses.toList()))
      ..orderBy([(t) => OrderingTerm.asc(t.startedAtMs)]);
    return query.watch().map((rows) => rows.map(_map).toList());
  }

  @override
  Future<void> delete(String id) async {
    try {
      final query = _db.delete<$RecordingsTable, RecordingRow>(_db.recordings)
        ..where((t) => t.id.equals(id));
      await query.go();
      EchoLog.info('数据', '录音片段已删除：$id');
    } catch (error, stackTrace) {
      EchoLog.error('数据', '录音片段删除失败：$id', error, stackTrace);
      rethrow;
    }
  }
}
