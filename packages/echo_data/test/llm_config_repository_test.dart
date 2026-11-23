/// `LlmConfigRepository` 的单元测试：容错回落、save/load 往返、原子写、
/// watch 推送，以及 v5 密钥迁移（migrated_secrets 两段式的第一段）。
library;

import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'helpers.dart';

void main() {
  group('LlmConfigRepository', () {
    late Directory root;
    late EchoPaths paths;
    late LlmConfigRepository repo;

    setUp(() async {
      root = await Directory.systemTemp.createTemp('llm_config_test');
      addTearDown(() => root.delete(recursive: true));
      paths = EchoPaths(Directory('${root.path}/data'));
      repo = LlmConfigRepository(paths);
    });

    test('文件缺失时 load 回落空配置，不抛异常', () async {
      final config = await repo.load();
      expect(config, const LlmConfigFile.empty());
      expect(config.providers, isEmpty);
      expect(config.assignments, const LlmAssignments());
    });

    test('JSON 损坏时 load 回落空配置，不抛异常', () async {
      await paths.llmConfigFile.parent.create(recursive: true);
      await paths.llmConfigFile.writeAsString('{not valid json');
      final config = await repo.load();
      expect(config, const LlmConfigFile.empty());
    });

    test('顶层结构不符（数组/字符串）时 load 回落空配置', () async {
      await paths.llmConfigFile.parent.create(recursive: true);
      await paths.llmConfigFile.writeAsString('[1, 2, 3]');
      expect(await repo.load(), const LlmConfigFile.empty());

      await paths.llmConfigFile.writeAsString('"just a string"');
      expect(await repo.load(), const LlmConfigFile.empty());
    });

    test('save 后 load 往返一致（含供应商、指派与迁移密钥）', () async {
      const config = LlmConfigFile(
        providers: [
          LlmProviderConfig(
            id: 'p1',
            name: '自建网关',
            protocol: LlmProtocol.openaiCompatible,
            baseUrl: 'https://gw.example.com/v1',
            apiKey: 'sk-test',
            models: [LlmModelEntry(id: 'm1', displayName: 'M1', contextLength: 128000)],
          ),
        ],
        assignments: LlmAssignments(summaryProviderId: 'p1', summaryModelId: 'm1'),
        asrApiKey: 'asr-key',
        feishuAppSecret: 'feishu-secret',
      );
      await repo.save(config);

      final back = await repo.load();
      expect(back, config);
      expect(back.providerById('p1')?.apiKey, 'sk-test');
    });

    test('原子写：成功后 .tmp 不残留，正文件为带缩进的 JSON', () async {
      await repo.save(const LlmConfigFile(asrApiKey: 'a'));
      expect(paths.llmConfigFile.existsSync(), isTrue);
      expect(File('${paths.llmConfigFile.path}.tmp').existsSync(), isFalse);

      final text = await paths.llmConfigFile.readAsString();
      expect(text, contains('\n  "schemaVersion"')); // withIndent 两空格缩进
      expect(jsonDecode(text), isA<Map<String, Object?>>());
    });

    test('watch：先推当前值，save 后推送新值', () async {
      final emitted = <LlmConfigFile>[];
      final sub = repo.watch().listen(emitted.add);
      addTearDown(sub.cancel);

      await pumpEventQueue();
      expect(emitted, hasLength(1)); // 当前值（空配置）
      expect(emitted.first, const LlmConfigFile.empty());

      await repo.save(const LlmConfigFile(asrApiKey: 'a'));
      await pumpEventQueue();
      expect(emitted, hasLength(2));
      expect(emitted.last.asrApiKey, 'a');

      await repo.save(const LlmConfigFile(asrApiKey: 'b'));
      await pumpEventQueue();
      expect(emitted, hasLength(3));
      expect(emitted.last.asrApiKey, 'b');
    });

    test('watch 在 save 之后订阅：首值是最新配置', () async {
      await repo.save(const LlmConfigFile(asrApiKey: 'latest'));
      final emitted = <LlmConfigFile>[];
      final sub = repo.watch().listen(emitted.add);
      addTearDown(sub.cancel);
      await pumpEventQueue();
      expect(emitted.single.asrApiKey, 'latest');
    });

    test('load 后 watch 的首值与 load 结果一致', () async {
      await repo.save(const LlmConfigFile(asrApiKey: 'x'));
      final loaded = await repo.load();
      expect(loaded.asrApiKey, 'x');

      final emitted = <LlmConfigFile>[];
      final sub = repo.watch().listen(emitted.add);
      addTearDown(sub.cancel);
      await pumpEventQueue();
      expect(emitted.single, loaded);
    });
  });

  group('schema v4 → v5 迁移（密钥迁出 SQLite）', () {
    test('secret.* 三键搬进 migrated_secrets 并从 app_config 删除，其余键不动', () async {
      final dir = await Directory.systemTemp.createTemp('echo_migration_v5_test');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/echo.sqlite');

      // 用 v4 版本的手写 DDL 建旧库（含 app_config），再以 v5 打开触发 onUpgrade。
      final oldDb = sqlite3.open(file.path);
      oldDb.execute('''
CREATE TABLE recordings (
  id TEXT NOT NULL PRIMARY KEY,
  started_at_ms INTEGER NOT NULL,
  duration_ms INTEGER NOT NULL,
  raw_path TEXT NOT NULL,
  denoised_path TEXT NULL,
  status INTEGER NOT NULL,
  error TEXT NULL,
  triage INTEGER NOT NULL DEFAULT 0,
  triage_note TEXT NULL,
  trashed_at_ms INTEGER NULL,
  trash_retention_days INTEGER NULL,
  title TEXT NULL
);
CREATE TABLE utterances (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  recording_id TEXT NOT NULL REFERENCES recordings(id) ON DELETE CASCADE,
  idx INTEGER NOT NULL,
  start_ms INTEGER NOT NULL,
  end_ms INTEGER NOT NULL,
  body TEXT NOT NULL,
  speaker INTEGER NULL,
  UNIQUE(recording_id, idx)
);
CREATE TABLE summaries (
  day TEXT NOT NULL PRIMARY KEY,
  markdown TEXT NOT NULL,
  generated_at_ms INTEGER NOT NULL,
  model TEXT NOT NULL,
  local_path TEXT NULL,
  feishu_doc_url TEXT NULL
);
CREATE TABLE weekly_summaries (
  week_start TEXT NOT NULL PRIMARY KEY,
  markdown TEXT NOT NULL,
  generated_at_ms INTEGER NOT NULL,
  model TEXT NOT NULL,
  local_path TEXT NULL,
  feishu_doc_url TEXT NULL
);
CREATE TABLE settings (
  id INTEGER NOT NULL PRIMARY KEY,
  payload TEXT NOT NULL
);
CREATE TABLE app_config (
  key TEXT NOT NULL PRIMARY KEY,
  value TEXT NOT NULL
);
''');
      oldDb.execute(
        "INSERT INTO app_config (key, value) VALUES ('${ConfigKeys.llmApiKey}', 'sk-old')",
      );
      oldDb.execute(
        "INSERT INTO app_config (key, value) VALUES ('${ConfigKeys.asrApiKey}', 'asr-old')",
      );
      oldDb.execute(
        "INSERT INTO app_config (key, value) VALUES ('${ConfigKeys.feishuAppSecret}', 'feishu-old')",
      );
      oldDb.execute(
        "INSERT INTO app_config (key, value) VALUES ('${ConfigKeys.modelTier}', 'high')",
      );
      oldDb.execute('PRAGMA user_version = 4');
      oldDb.close();

      final db = EchoDatabase(NativeDatabase(file));
      addTearDown(db.close);

      // 第一段：三键原样进中转表。
      final carryover = SecretCarryover(db);
      final secrets = await carryover.readCarriedSecrets();
      expect(secrets.llmApiKey, 'sk-old');
      expect(secrets.asrApiKey, 'asr-old');
      expect(secrets.feishuAppSecret, 'feishu-old');
      expect(secrets.isEmpty, isFalse);

      // 原键已从 app_config 删除，非密钥键保留。
      final config = DriftConfigStore(db);
      expect(await config.read(ConfigKeys.llmApiKey), isNull);
      expect(await config.read(ConfigKeys.asrApiKey), isNull);
      expect(await config.read(ConfigKeys.feishuAppSecret), isNull);
      expect(await config.read(ConfigKeys.modelTier), 'high');

      // 第二段：清空中转表（幂等）。
      await carryover.clear();
      expect((await carryover.readCarriedSecrets()).isEmpty, isTrue);
      await carryover.clear(); // 再清一次不抛错
    });

    test('无密钥的 v4 库迁移后中转表为空，readCarriedSecrets 返回全空', () async {
      final dir = await Directory.systemTemp.createTemp('echo_migration_v5_empty_test');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/echo.sqlite');

      final oldDb = sqlite3.open(file.path);
      // 建最小表集：迁移 SQL 只碰 app_config，其余表用 m.createAll 之外的手写
      // 最小集即可（drift 迁移按需建缺失表，不校验旧表结构）。
      oldDb.execute('CREATE TABLE app_config (key TEXT NOT NULL PRIMARY KEY, value TEXT NOT NULL)');
      oldDb.execute('PRAGMA user_version = 4');
      oldDb.close();

      final db = EchoDatabase(NativeDatabase(file));
      addTearDown(db.close);

      final secrets = await SecretCarryover(db).readCarriedSecrets();
      expect(secrets.isEmpty, isTrue);
      expect(secrets.llmApiKey, '');
      expect(secrets.asrApiKey, '');
      expect(secrets.feishuAppSecret, '');
    });

    test('新装库（onCreate）直接建出 migrated_secrets 表', () async {
      final db = openTestDb();
      addTearDown(db.close);

      final rows = await db
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'migrated_secrets'",
          )
          .get();
      expect(rows, hasLength(1));
      expect(await SecretCarryover(db).readCarriedSecrets().then((s) => s.isEmpty), isTrue);
    });
  });
}
