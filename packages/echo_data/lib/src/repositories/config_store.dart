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
    try {
      final query = _db.select<$AppConfigEntriesTable, AppConfigRow>(_db.appConfigEntries)
        ..where((t) => t.key.equals(key));
      final row = await query.getSingleOrNull();
      return row?.value;
    } catch (error, stackTrace) {
      EchoLog.error('配置', '读取配置失败：$key', error, stackTrace);
      rethrow;
    }
  }

  @override
  Future<void> write(String key, String? value) async {
    echoLog('配置', value == null ? '删除配置 $key' : '写入配置 $key = ${_valueForLog(key, value)}');
    try {
      if (value == null) {
        final query = _db.delete<$AppConfigEntriesTable, AppConfigRow>(_db.appConfigEntries)
          ..where((t) => t.key.equals(key));
        await query.go();
        return;
      }
      await _db
          .into<$AppConfigEntriesTable, AppConfigRow>(_db.appConfigEntries)
          .insertOnConflictUpdate(AppConfigEntriesCompanion.insert(key: key, value: value));
    } catch (error, stackTrace) {
      EchoLog.error('配置', '写入配置失败：$key', error, stackTrace);
      rethrow;
    }
  }

  /// 配置值的日志形：密钥键打码为 `***（长度 N）`，普通键打简短值。
  ///
  /// 键名含 secret / apiKey / token（大小写不敏感，`_`、`-` 等分隔符不影响
  /// 判定，如 `secret.llm.api_key`）视为密钥。
  String _valueForLog(String key, String value) {
    final normalized = key.toLowerCase().replaceAll(RegExp(r'[_\-]'), '');
    final isSecret =
        normalized.contains('secret') ||
        normalized.contains('apikey') ||
        normalized.contains('token');
    if (isSecret) {
      return '***（长度 ${value.length}）';
    }
    return value.length <= 60 ? value : '${value.substring(0, 60)}…（共 ${value.length} 字符）';
  }
}
