/// `SecretStore` 的 flutter_secure_storage 实现：密钥存系统钥匙串 / Keystore。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// 安全存储封装。
///
/// 构造函数可注入 [FlutterSecureStorage]（测试时配合
/// `TestFlutterSecureStoragePlatform` 使用）；生产环境用默认实例。
class SecureSecretStore implements SecretStore {
  /// [storage] 省略时创建默认实例。
  SecureSecretStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String? value) async {
    // flutter_secure_storage 对 null 值本身就是删除语义，这里显式表达。
    if (value == null) {
      await _storage.delete(key: key);
    } else {
      await _storage.write(key: key, value: value);
    }
  }
}
