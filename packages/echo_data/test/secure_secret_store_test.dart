/// SecureSecretStore 测试：用包自带的 TestFlutterSecureStoragePlatform 模拟。
library;

import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart'
    show TestFlutterSecureStoragePlatform;
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Map<String, String> backing;
  late SecureSecretStore store;

  setUp(() {
    backing = {};
    FlutterSecureStoragePlatform.instance = TestFlutterSecureStoragePlatform(backing);
    store = SecureSecretStore(storage: FlutterSecureStorage());
  });

  test('读取不存在的键返回 null', () async {
    expect(await store.read(SecretKeys.llmApiKey), isNull);
  });

  test('写入后可读回', () async {
    await store.write(SecretKeys.llmApiKey, 'sk-xxx');
    expect(await store.read(SecretKeys.llmApiKey), 'sk-xxx');
    expect(backing[SecretKeys.llmApiKey], 'sk-xxx');
  });

  test('写入 null 等价于删除', () async {
    await store.write(SecretKeys.feishuAppSecret, 's');
    await store.write(SecretKeys.feishuAppSecret, null);
    expect(await store.read(SecretKeys.feishuAppSecret), isNull);
    expect(backing.containsKey(SecretKeys.feishuAppSecret), isFalse);
  });

  test('多键互不影响', () async {
    await store.write(SecretKeys.llmApiKey, 'a');
    await store.write(SecretKeys.feishuAppSecret, 'b');
    await store.write(SecretKeys.llmApiKey, null);

    expect(await store.read(SecretKeys.llmApiKey), isNull);
    expect(await store.read(SecretKeys.feishuAppSecret), 'b');
  });
}
