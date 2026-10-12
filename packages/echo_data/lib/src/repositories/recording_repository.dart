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
  );

  RecordingsCompanion _companion(Recording r) => RecordingsCompanion.insert(
    id: r.id,
    startedAtMs: r.startedAt.millisecondsSinceEpoch,
    durationMs: r.duration.inMilliseconds,
    rawPath: r.rawPath,
    denoisedPath: Value(r.denoisedPath),
    status: r.status,
    error: Value(r.error),
  );

  /// [day] 本地时区当天的 [00:00, 次日 00:00) 区间（毫秒，闭开转闭闭）。
  (int, int) _dayRange(DateTime day) {
    final start = DateTime(day.year, day.month, day.day);
    // 用日历加一天而非加 24 小时，夏令时切换日也正确。
    final end = DateTime(day.year, day.month, day.day + 1);
    return (start.millisecondsSinceEpoch, end.millisecondsSinceEpoch - 1);
  }

  @override
  Future<void> upsert(Recording recording) => _db
      .into<$RecordingsTable, RecordingRow>(_db.recordings)
      .insertOnConflictUpdate(_companion(recording));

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
  Future<List<Recording>> byDay(DateTime day) {
    final (startMs, endMs) = _dayRange(day);
    final query = _db.select<$RecordingsTable, RecordingRow>(_db.recordings)
      ..where((t) => t.startedAtMs.isBetweenValues(startMs, endMs))
      ..orderBy([(t) => OrderingTerm.asc(t.startedAtMs)]);
    return query.get().then((rows) => rows.map(_map).toList());
  }

  @override
  Future<List<Recording>> pending() {
    final query = _db.select<$RecordingsTable, RecordingRow>(_db.recordings)
      ..where(
        (t) => t.status.isInValues([
          ProcessingStatus.recorded,
          ProcessingStatus.denoised,
          ProcessingStatus.failed,
        ]),
      )
      ..orderBy([(t) => OrderingTerm.asc(t.startedAtMs)]);
    return query.get().then((rows) => rows.map(_map).toList());
  }

  @override
  Stream<List<Recording>> watchDay(DateTime day) {
    final (startMs, endMs) = _dayRange(day);
    final query = _db.select<$RecordingsTable, RecordingRow>(_db.recordings)
      ..where((t) => t.startedAtMs.isBetweenValues(startMs, endMs))
      ..orderBy([(t) => OrderingTerm.asc(t.startedAtMs)]);
    return query.watch().map((rows) => rows.map(_map).toList());
  }

  @override
  Future<void> delete(String id) {
    final query = _db.delete<$RecordingsTable, RecordingRow>(_db.recordings)
      ..where((t) => t.id.equals(id));
    return query.go();
  }
}
