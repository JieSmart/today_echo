/// 旧版配置迁移测试：tier.txt / state.json / .first_launch_done / 旧钥匙串条目
/// 一次性搬进 SQLite，旧载体清理，二次运行幂等。
library;

import 'dart:io';

import 'package:drift/native.dart';
import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/services/config_migration.dart';

/// 内存版旧钥匙串（模拟迁移前的 flutter_secure_storage）。
final class FakeLegacySecrets implements SecretStore {
  final values = <String, String>{};
  int readCount = 0;

  @override
  Future<String?> read(String key) async {
    readCount++;
    return values[key];
  }

  @override
  Future<void> write(String key, String? value) async {
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }
}

void main() {
  late Directory dataRoot;
  late Directory modelsRoot;
  late EchoDatabase db;
  late DriftConfigStore config;
  late FakeLegacySecrets legacySecrets;
  late List<Object> errors;

  LegacyConfigImporter importer() => LegacyConfigImporter(
    config: config,
    legacySecrets: legacySecrets,
    dataRoot: dataRoot,
    modelsRoot: modelsRoot,
    onError: (error, stack) => errors.add(error),
  );

  File tierFile() => File('${modelsRoot.path}/tier.txt');
  File stateFile() => File('${dataRoot.path}/state.json');
  File firstLaunchFile() => File('${dataRoot.path}/.first_launch_done');

  setUp(() async {
    dataRoot = await Directory.systemTemp.createTemp('echo_migration_data');
    modelsRoot = await Directory.systemTemp.createTemp('echo_migration_models');
    db = EchoDatabase(NativeDatabase.memory());
    config = DriftConfigStore(db);
    legacySecrets = FakeLegacySecrets();
    errors = [];
  });

  tearDown(() async {
    await db.close();
    await dataRoot.delete(recursive: true);
    await modelsRoot.delete(recursive: true);
  });

  void seedLegacyFiles() {
    tierFile()
      ..createSync(recursive: true)
      ..writeAsStringSync('high');
    stateFile()
      ..createSync(recursive: true)
      ..writeAsStringSync('{"listening":true}');
    firstLaunchFile().createSync(recursive: true);
    legacySecrets.values[SecretKeys.llmApiKey] = 'sk-legacy';
    legacySecrets.values[SecretKeys.feishuAppSecret] = 'fs-legacy';
  }

  test('四类旧配置全部搬进 SQLite，旧载体被清理', () async {
    seedLegacyFiles();

    await importer().run();

    expect(await config.read(ConfigKeys.modelTier), 'high');
    expect(await config.read(ConfigKeys.listening), 'true');
    expect(await config.read(ConfigKeys.firstLaunchDone), 'true');
    expect(await config.read(ConfigKeys.llmApiKey), 'sk-legacy');
    expect(await config.read(ConfigKeys.feishuAppSecret), 'fs-legacy');
    expect(await config.read(ConfigKeys.configMigrated), 'true');

    // 三个旧文件都已删除。
    expect(tierFile().existsSync(), isFalse);
    expect(stateFile().existsSync(), isFalse);
    expect(firstLaunchFile().existsSync(), isFalse);

    // 钥匙串条目被清除。
    expect(legacySecrets.values, isEmpty);
    expect(errors, isEmpty);
  });

  test('二次 run 幂等：不再读取钥匙串、不覆盖库里的值', () async {
    seedLegacyFiles();
    await importer().run();

    legacySecrets.readCount = 0;
    legacySecrets.values[SecretKeys.llmApiKey] = 'should-not-be-read';
    await importer().run();

    expect(legacySecrets.readCount, 0); // 已迁移 → 直接返回
    expect(await config.read(ConfigKeys.llmApiKey), 'sk-legacy');
  });

  test('库里已有值时以库为准，旧文件与钥匙串条目仍被清理', () async {
    seedLegacyFiles();
    await config.write(ConfigKeys.modelTier, 'medium');
    await config.write(ConfigKeys.llmApiKey, 'sk-new');

    await importer().run();

    expect(await config.read(ConfigKeys.modelTier), 'medium');
    expect(await config.read(ConfigKeys.llmApiKey), 'sk-new');
    expect(tierFile().existsSync(), isFalse);
    expect(legacySecrets.values, isEmpty);
  });

  test('state.json 内容损坏：删除文件、不写监听键，迁移仍完成', () async {
    seedLegacyFiles();
    stateFile().writeAsStringSync('not json at all');

    await importer().run();

    expect(await config.read(ConfigKeys.listening), isNull);
    expect(stateFile().existsSync(), isFalse);
    expect(errors, isNotEmpty); // 解析失败记日志
    expect(await config.read(ConfigKeys.configMigrated), 'true');
  });

  test('没有旧载体时直接写好迁移标记，不报错', () async {
    await importer().run();

    expect(await config.read(ConfigKeys.configMigrated), 'true');
    expect(await config.read(ConfigKeys.modelTier), isNull);
    expect(await config.read(ConfigKeys.listening), isNull);
    expect(legacySecrets.values, isEmpty);
    expect(errors, isEmpty);
  });

  test('单步失败不阻断后续步骤（钥匙串读取抛错仍完成其余迁移）', () async {
    seedLegacyFiles();
    final throwing = _ThrowingSecrets();
    await LegacyConfigImporter(
      config: config,
      legacySecrets: throwing,
      dataRoot: dataRoot,
      modelsRoot: modelsRoot,
      onError: (error, stack) => errors.add(error),
    ).run();

    expect(await config.read(ConfigKeys.modelTier), 'high');
    expect(await config.read(ConfigKeys.listening), 'true');
    expect(await config.read(ConfigKeys.firstLaunchDone), 'true');
    expect(errors, isNotEmpty);
  });
}

/// 读钥匙串就抛错的实现（验证单步隔离）。
final class _ThrowingSecrets implements SecretStore {
  @override
  Future<String?> read(String key) async => throw StateError('钥匙串不可用');

  @override
  Future<void> write(String key, String? value) async => throw StateError('钥匙串不可用');
}
