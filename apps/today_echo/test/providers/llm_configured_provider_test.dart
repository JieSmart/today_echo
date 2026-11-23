/// llmConfiguredProvider（StreamProvider 化）测试：fake 仓储 save 后 provider
/// 值立即翻转——总结页引导卡「即配即消」的判定层依据。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/ui/demo/demo.dart';
import 'package:today_echo/ui/providers/providers.dart';

void main() {
  late DemoLlmConfigRepository repo;

  setUp(() {
    repo = DemoLlmConfigRepository(const LlmConfigFile.empty());
  });

  ProviderContainer makeContainer() {
    final container = ProviderContainer(
      overrides: <Override>[llmConfigRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
    return container;
  }

  /// 构造「配置齐备」的配置（启用供应商 + baseUrl/key + 指派模型齐备）。
  LlmConfigFile configuredFile({bool enabled = true}) => LlmConfigFile(
    providers: [
      LlmProviderConfig(
        id: 'p1',
        name: '端点',
        baseUrl: 'https://api.example.com/v1',
        apiKey: 'sk-x',
        enabled: enabled,
        models: const [LlmModelEntry(id: 'glm-5.3')],
      ),
    ],
    assignments: const LlmAssignments(summaryProviderId: 'p1', summaryModelId: 'glm-5.3'),
  );

  test('空配置 → false；save 齐备配置后翻转为 true（即配即消）', () async {
    final container = makeContainer();
    final sub = container.listen(llmConfiguredProvider, (_, _) {});
    addTearDown(sub.close);

    await pumpEventQueue();
    expect(container.read(llmConfiguredProvider).value, isFalse);

    await repo.save(configuredFile());
    await pumpEventQueue();
    expect(container.read(llmConfiguredProvider).value, isTrue);
  });

  test('反向翻转：停用供应商后回 false', () async {
    final container = makeContainer();
    final sub = container.listen(llmConfiguredProvider, (_, _) {});
    addTearDown(sub.close);

    await repo.save(configuredFile());
    await pumpEventQueue();
    expect(container.read(llmConfiguredProvider).value, isTrue);

    await repo.save(configuredFile(enabled: false));
    await pumpEventQueue();
    expect(container.read(llmConfiguredProvider).value, isFalse);
  });

  test('口径：baseUrl / apiKey / 指派模型任一缺失都算未配置', () async {
    final container = makeContainer();
    final sub = container.listen(llmConfiguredProvider, (_, _) {});
    addTearDown(sub.close);

    // 有供应商但缺 baseUrl。
    await repo.save(
      configuredFile().copyWith(
        providers: [
          configuredFile()
              .providers
              .first
              .copyWith(baseUrl: ' ', models: const [LlmModelEntry(id: 'glm-5.3')]),
        ],
      ),
    );
    await pumpEventQueue();
    expect(container.read(llmConfiguredProvider).value, isFalse);

    // 齐备但指派模型不在该供应商下。
    await repo.save(
      configuredFile().copyWith(
        assignments: const LlmAssignments(summaryProviderId: 'p1', summaryModelId: 'other'),
      ),
    );
    await pumpEventQueue();
    expect(container.read(llmConfiguredProvider).value, isFalse);
  });

  test('watch 首值反映已存在的配置（重开页面即正确）', () async {
    await repo.save(configuredFile());
    final container = makeContainer();
    final sub = container.listen(llmConfiguredProvider, (_, _) {});
    addTearDown(sub.close);
    await pumpEventQueue();
    expect(container.read(llmConfiguredProvider).value, isTrue);
  });
}
