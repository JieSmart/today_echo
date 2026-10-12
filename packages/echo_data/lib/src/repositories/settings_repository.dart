/// `SettingsRepository` 的 drift 实现：单行 JSON 存储的应用设置。
library;

import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:echo_core/echo_core.dart';

import '../db/echo_database.dart';

/// 应用设置仓储。settings 表恒为单行（id = 1）。
class DriftSettingsRepository implements SettingsRepository {
  /// 绑定数据库实例。
  DriftSettingsRepository(this._db);

  final EchoDatabase _db;

  static const int _singleRowId = 1;

  AppSettings _parse(SettingsRow? row) {
    if (row == null) {
      return const AppSettings();
    }
    final decoded = jsonDecode(row.payload);
    if (decoded is! Map<String, Object?>) {
      return const AppSettings();
    }
    return AppSettings.fromJson(decoded);
  }

  @override
  Future<AppSettings> load() async {
    final query = _db.select<$SettingsTable, SettingsRow>(_db.settings)
      ..where((t) => t.id.equals(_singleRowId));
    final row = await query.getSingleOrNull();
    return _parse(row);
  }

  @override
  Future<void> save(AppSettings settings) => _db
      .into<$SettingsTable, SettingsRow>(_db.settings)
      .insertOnConflictUpdate(
        SettingsCompanion.insert(id: Value(_singleRowId), payload: jsonEncode(settings.toJson())),
      );

  @override
  Stream<AppSettings> watch() {
    final query = _db.select<$SettingsTable, SettingsRow>(_db.settings)
      ..where((t) => t.id.equals(_singleRowId));
    return query.watchSingleOrNull().map(_parse);
  }
}
