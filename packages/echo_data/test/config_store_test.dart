/// 配置存储测试：app_config 键值表读写、覆盖、删除，密钥前缀映射与 SecretStore 语义。
library;

import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  group('DriftConfigStore', () {
    late EchoDatabase db;
    late DriftConfigStore store;

    setUp(() {
      db = openTestDb();
      store = DriftConfigStore(db);
    });

    tearDown(() => db.close());

    test('读取不存在的键返回 null', () async {
      expect(await store.read(ConfigKeys.modelTier), isNull);
    });

    test('写入后可读回，同键覆盖', () async {
      await store.write(ConfigKeys.modelTier, 'medium');
      expect(await store.read(ConfigKeys.modelTier), 'medium');
      await store.write(ConfigKeys.modelTier, 'high');
      expect(await store.read(ConfigKeys.modelTier), 'high');
    });

    test('写入 null 等价于删除', () async {
      await store.write(ConfigKeys.listening, 'true');
      await store.write(ConfigKeys.listening, null);
      expect(await store.read(ConfigKeys.listening), isNull);
    });

    test('删除不存在的键不报错', () async {
      await store.write('never.written', null);
      expect(await store.read('never.written'), isNull);
    });

    test('多键互不影响', () async {
      await store.write(ConfigKeys.modelTier, 'low');
      await store.write(ConfigKeys.firstLaunchDone, 'true');
      await store.write(ConfigKeys.modelTier, null);

      expect(await store.read(ConfigKeys.modelTier), isNull);
      expect(await store.read(ConfigKeys.firstLaunchDone), 'true');
    });
  });

  group('SqliteSecretStore', () {
    late EchoDatabase db;
    late DriftConfigStore config;
    late SqliteSecretStore secrets;

    setUp(() {
      db = openTestDb();
      config = DriftConfigStore(db);
      secrets = SqliteSecretStore(config);
    });

    tearDown(() => db.close());

    test('逻辑键映射到 secret. 前缀的存储键', () async {
      await secrets.write(SecretKeys.llmApiKey, 'sk-xxx');
      await secrets.write(SecretKeys.feishuAppSecret, 'fs-xxx');

      expect(await config.read(ConfigKeys.llmApiKey), 'sk-xxx');
      expect(await config.read(ConfigKeys.feishuAppSecret), 'fs-xxx');
      expect(await config.read('${ConfigKeys.secretPrefix}${SecretKeys.llmApiKey}'), 'sk-xxx');
      // 不落在无前缀的普通键上。
      expect(await config.read(SecretKeys.llmApiKey), isNull);
    });

    test('读取不存在的密钥返回 null', () async {
      expect(await secrets.read(SecretKeys.llmApiKey), isNull);
    });

    test('写入 null 删除对应密钥，不影响其他密钥', () async {
      await secrets.write(SecretKeys.llmApiKey, 'a');
      await secrets.write(SecretKeys.feishuAppSecret, 'b');
      await secrets.write(SecretKeys.llmApiKey, null);

      expect(await secrets.read(SecretKeys.llmApiKey), isNull);
      expect(await secrets.read(SecretKeys.feishuAppSecret), 'b');
    });
  });
}
