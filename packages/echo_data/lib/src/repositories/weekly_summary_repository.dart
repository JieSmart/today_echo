/// `WeeklySummaryRepository` 的 drift 实现：每周总结的保存、查询与监听。
library;

import 'package:drift/drift.dart';
import 'package:echo_core/echo_core.dart';

import '../db/echo_database.dart';

/// 每周总结仓储。周以周一日期键 `YYYY-MM-DD` 标识。
class DriftWeeklySummaryRepository implements WeeklySummaryRepository {
  /// 绑定数据库实例。
  DriftWeeklySummaryRepository(this._db);

  final EchoDatabase _db;

  /// 把 [weekStart] 归一化为该周周一的本地时区日期键 `YYYY-MM-DD`。
  /// 容错：调用方若传了周中某天，也归一到同周周一（与 UI 的
  /// weekStartOf 口径一致），避免「同一周查不到」的静默错误。
  static String weekStartKey(DateTime weekStart) {
    final local = DateTime(weekStart.year, weekStart.month, weekStart.day);
    final monday = local.subtract(Duration(days: local.weekday - 1));
    String two(int v) => v.toString().padLeft(2, '0');
    return '${monday.year.toString().padLeft(4, '0')}-'
        '${two(monday.month)}-${two(monday.day)}';
  }

  @override
  Future<void> save(WeeklySummary summary) async {
    try {
      await _db
          .into<$WeeklySummariesTable, WeeklySummaryRow>(_db.weeklySummaries)
          .insertOnConflictUpdate(
            WeeklySummariesCompanion.insert(
              weekStart: weekStartKey(summary.weekStart),
              markdown: summary.markdown,
              generatedAtMs: summary.createdAt.millisecondsSinceEpoch,
              model: summary.model,
              localPath: Value(summary.localPath),
              feishuDocUrl: Value(summary.feishuUrl),
            ),
          );
      EchoLog.debug(
        '数据',
        '每周总结已保存：${weekStartKey(summary.weekStart)}，正文 ${summary.markdown.length} 字',
      );
    } catch (error, stackTrace) {
      EchoLog.error('数据', '每周总结保存失败：${weekStartKey(summary.weekStart)}', error, stackTrace);
      rethrow;
    }
  }

  @override
  Future<WeeklySummary?> byWeekStart(DateTime weekStart) async {
    final query = _db.select<$WeeklySummariesTable, WeeklySummaryRow>(_db.weeklySummaries)
      ..where((t) => t.weekStart.equals(weekStartKey(weekStart)));
    final row = await query.getSingleOrNull();
    if (row == null) return null;
    return _map(row, weekStart);
  }

  @override
  Stream<WeeklySummary?> watchWeekStart(DateTime weekStart) {
    final query = _db.select<$WeeklySummariesTable, WeeklySummaryRow>(_db.weeklySummaries)
      ..where((t) => t.weekStart.equals(weekStartKey(weekStart)));
    return query.watchSingleOrNull().map((row) {
      return row == null ? null : _map(row, weekStart);
    });
  }

  WeeklySummary _map(WeeklySummaryRow row, DateTime weekStart) {
    final local = DateTime(weekStart.year, weekStart.month, weekStart.day);
    final monday = local.subtract(Duration(days: local.weekday - 1));
    return WeeklySummary(
      // 归一化为周一 00:00，保证只表示周起点本身。
      weekStart: monday,
      markdown: row.markdown,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row.generatedAtMs),
      model: row.model,
      localPath: row.localPath,
      feishuUrl: row.feishuDocUrl,
    );
  }
}
