/// `AppBootstrap.carryOverSecrets`（v5 密钥迁移第二段）的单元测试：内存库
/// 预置中转表数据 + 临时目录 llm.json 仓储驱动，覆盖首迁、重跑合并、幂等
/// 清表与空壳供应商四种路径。
library;

import 'dart:io';

import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/bootstrap/app_bootstrap.dart';

void main() {
  late Directory root;
  late EchoPaths paths;
  late EchoDatabase db;
  late LlmConfigRepository repo;
  late SecretCarryover carryover;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('carry_over_secrets_test');
    addTearDown(() => root.delete(recursive: true));
    paths = EchoPaths(Directory('${root.path}/data'));
    db = EchoDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    repo = LlmConfigRepository(paths);
    carryover = SecretCarryover(db);
  });

  /// 往中转表预置一行（模拟 v5 表迁移第一段的产物）。
  Future<void> seedCarry(String key, String value) async {
    await db.customInsert(
      'INSERT INTO migrated_secrets (id, value) VALUES (?1, ?2)',
      variables: [Variable.withString(key), Variable.withString(value)],
    );
  }

  test('首迁：三键进 JSON + 迁移供应商建 + assignments 指派 + 中转表清空', () async {
    await seedCarry(ConfigKeys.llmApiKey, 'sk-old');
    await seedCarry(ConfigKeys.asrApiKey, 'asr-old');
    await seedCarry(ConfigKeys.feishuAppSecret, 'fs-old');

    await AppBootstrap.carryOverSecrets(
      carryover: carryover,
      llmConfig: repo,
      // 旧设置字段非空：迁移供应商带端点与模型，并指派给总结与判定。
      settings: const AppSettings(llmBaseUrl: 'https://gw.example.com/v1', llmModel: 'glm-4.7'),
    );

    final file = await repo.load();
    expect(file.providerById('migrated'), isNotNull);
    expect(file.providerById('migrated')!.apiKey, 'sk-old');
    expect(file.providerById('migrated')!.enabled, isTrue);
    expect(file.assignments.summaryProviderId, 'migrated');
    expect(file.assignments.summaryModelId, 'glm-4.7');
    expect(file.assignments.judgeProviderId, 'migrated');
    expect(file.assignments.judgeModelId, 'glm-4.7');
    expect(file.asrApiKey, 'asr-old');
    expect(file.feishuAppSecret, 'fs-old');

    final carried = await carryover.readCarriedSecrets();
    expect(carried.isEmpty, isTrue, reason: '落盘成功后中转表应清空');
  });

  test('llmApiKey 为空时不建空壳供应商，只写根字段', () async {
    await seedCarry(ConfigKeys.asrApiKey, 'asr-old');
    await seedCarry(ConfigKeys.feishuAppSecret, 'fs-old');

    await AppBootstrap.carryOverSecrets(
      carryover: carryover,
      llmConfig: repo,
      settings: const AppSettings(llmBaseUrl: 'https://gw.example.com/v1', llmModel: 'glm-4.7'),
    );

    final file = await repo.load();
    expect(file.providerById('migrated'), isNull, reason: '没有 key 的供应商是永远连不上的空壳');
    expect(file.providers, isEmpty);
    expect(file.asrApiKey, 'asr-old');
    expect(file.feishuAppSecret, 'fs-old');
    expect((await carryover.readCarriedSecrets()).isEmpty, isTrue);
  });

  test('重跑合并：中转表有残留但供应商已存在时只补根字段，不动供应商与指派', () async {
    // 上次落盘成功但清表失败：文件里已有 migrated 供应商，中转表残留。
    await repo.save(
      const LlmConfigFile(
        providers: [
          LlmProviderConfig(id: 'migrated', name: '已有配置', apiKey: 'sk-old'),
        ],
        assignments: LlmAssignments(
          summaryProviderId: 'migrated',
          summaryModelId: 'glm-4.7',
          judgeProviderId: 'migrated',
          judgeModelId: 'glm-4.7',
        ),
        asrApiKey: 'asr-old',
      ),
    );
    await seedCarry(ConfigKeys.llmApiKey, 'sk-old');
    await seedCarry(ConfigKeys.feishuAppSecret, 'fs-new');

    await AppBootstrap.carryOverSecrets(
      carryover: carryover,
      llmConfig: repo,
      settings: const AppSettings(),
    );

    final file = await repo.load();
    // 供应商与指派保持原样（不重复追加 migrated）。
    expect(file.providers, hasLength(1));
    expect(file.providerById('migrated')!.apiKey, 'sk-old');
    expect(file.assignments.summaryProviderId, 'migrated');
    // 根字段按「残留值优先」补齐：feishu 补进，asr 保留原值。
    expect(file.feishuAppSecret, 'fs-new');
    expect(file.asrApiKey, 'asr-old');
    expect((await carryover.readCarriedSecrets()).isEmpty, isTrue);
  });

  test('幂等清表：中转表为空时不动 llm.json', () async {
    await repo.save(const LlmConfigFile(asrApiKey: 'kept'));

    await AppBootstrap.carryOverSecrets(
      carryover: carryover,
      llmConfig: repo,
      settings: const AppSettings(),
    );

    final file = await repo.load();
    expect(file.asrApiKey, 'kept', reason: '中转表为空不应触碰文件');
    expect(file.providers, isEmpty);
  });
}
