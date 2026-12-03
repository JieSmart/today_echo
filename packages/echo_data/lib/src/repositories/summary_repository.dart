/// `SummaryRepository` 的 drift 实现：每日总结的保存、查询与监听。
library;

import 'package:drift/drift.dart';
import 'package:echo_core/echo_core.dart';

import '../db/echo_database.dart';

/// 每日总结仓储。日期以本地时区 `YYYY-MM-DD` 文本为主键。
class DriftSummaryRepository implements SummaryRepository {
  /// 绑定数据库实例。
  DriftSummaryRepository(this._db);

  final EchoDatabase _db;

  /// 把 [day] 归一化为本地时区日期键 `YYYY-MM-DD`。
  static String dayKey(DateTime day) {
    final local = DateTime(day.year, day.month, day.day);
    String two(int v) => v.toString().padLeft(2, '0');
    return '${local.year.toString().padLeft(4, '0')}-'
        '${two(local.month)}-${two(local.day)}';
  }

  @override
  Future<void> save(DailySummary summary) async {
    try {
      await _db
          .into<$SummariesTable, SummaryRow>(_db.summaries)
          .insertOnConflictUpdate(
            SummariesCompanion.insert(
              day: dayKey(summary.day),
              markdown: summary.markdown,
              generatedAtMs: summary.createdAt.millisecondsSinceEpoch,
              model: summary.model,
              localPath: Value(summary.localPath),
              feishuDocUrl: Value(summary.feishuUrl),
            ),
          );
      EchoLog.debug('数据', '每日总结已保存：${dayKey(summary.day)}，正文 ${summary.markdown.length} 字');
    } catch (error, stackTrace) {
      EchoLog.error('数据', '每日总结保存失败：${dayKey(summary.day)}', error, stackTrace);
      rethrow;
    }
  }

  @override
  Future<List<DailySummary>> all() async {
    final rows = await _db.select<$SummariesTable, SummaryRow>(_db.summaries).get();
    final summaries = [
      for (final row in rows)
        _map(
          row,
          // 行主键就是本地日期键，反解回当天 00:00。
          DateTime.parse(row.day),
        ),
    ];
    EchoLog.debug('数据', '每日总结全量查询：${summaries.length} 条');
    return summaries;
  }

  @override
  Future<DailySummary?> byDay(DateTime day) async {
    final query = _db.select<$SummariesTable, SummaryRow>(_db.summaries)
      ..where((t) => t.day.equals(dayKey(day)));
    final row = await query.getSingleOrNull();
    if (row == null) return null;
    return _map(row, day);
  }

  @override
  Stream<DailySummary?> watchDay(DateTime day) {
    final query = _db.select<$SummariesTable, SummaryRow>(_db.summaries)
      ..where((t) => t.day.equals(dayKey(day)));
    return query.watchSingleOrNull().map((row) {
      return row == null ? null : _map(row, day);
    });
  }

  DailySummary _map(SummaryRow row, DateTime day) => DailySummary(
    // 归一化为当天 00:00，保证只表示日期本身。
    day: DateTime(day.year, day.month, day.day),
    markdown: row.markdown,
    createdAt: DateTime.fromMillisecondsSinceEpoch(row.generatedAtMs),
    model: row.model,
    localPath: row.localPath,
    feishuUrl: row.feishuDocUrl,
  );
}
