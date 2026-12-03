/// `SecretStore` 的 SQLite 实现：密钥明文存本机数据库的 app_config 表。
///
/// 键名统一加 `ConfigKeys.secretPrefix` 前缀，与普通配置同表不同键；
/// 安全性依赖应用私有数据目录的文件权限（本机单用户应用），不再使用
/// 系统钥匙串 / Android Keystore。
library;

import 'package:echo_core/echo_core.dart';

/// 基于 [ConfigStore] 的密钥存储。
///
/// [SecretKeys.llmApiKey] 等逻辑键映射为 `ConfigKeys.llmApiKey` 等存储键；
/// 写入 null 等价于删除。
final class SqliteSecretStore implements SecretStore {
  /// 绑定统一的配置存储（生产传 `DriftConfigStore`）。
  SqliteSecretStore(this._config);

  final ConfigStore _config;

  String _storageKey(String key) => '${ConfigKeys.secretPrefix}$key';

  @override
  Future<String?> read(String key) async {
    final value = await _config.read(_storageKey(key));
    EchoLog.debug('配置', '读取密钥 $key（${value == null || value.isEmpty ? '无' : '有'}）');
    return value;
  }

  @override
  Future<void> write(String key, String? value) {
    EchoLog.debug('配置', value == null ? '删除密钥 $key' : '写入密钥 $key（值不落日志）');
    return _config.write(_storageKey(key), value);
  }
}
