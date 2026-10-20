/// `ConfigStore` 的 drift 实现：app_config 键值表。
///
/// 所有配置（密钥、模型档位、监听/首启标记）统一落在 `echo.sqlite`，
/// 不再使用系统钥匙串或数据目录下的小文件。
library;

import 'package:echo_core/echo_core.dart';

import '../db/echo_database.dart';

/// 基于 drift `app_config` 表的键值存储。
///
/// 值为 null 表示删除该键；读取不存在的键返回 null。
final class DriftConfigStore implements ConfigStore {
  /// 绑定数据库实例。
  DriftConfigStore(this._db);

  final EchoDatabase _db;

  @override
  Future<String?> read(String key) async {
    final query = _db.select<$AppConfigEntriesTable, AppConfigRow>(_db.appConfigEntries)
      ..where((t) => t.key.equals(key));
    final row = await query.getSingleOrNull();
    return row?.value;
  }

  @override
  Future<void> write(String key, String? value) async {
    if (value == null) {
      final query = _db.delete<$AppConfigEntriesTable, AppConfigRow>(_db.appConfigEntries)
        ..where((t) => t.key.equals(key));
      await query.go();
      return;
    }
    await _db
        .into<$AppConfigEntriesTable, AppConfigRow>(_db.appConfigEntries)
        .insertOnConflictUpdate(AppConfigEntriesCompanion.insert(key: key, value: value));
  }
}
