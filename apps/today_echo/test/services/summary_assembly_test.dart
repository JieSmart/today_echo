/// 总结现组装测试：指派解析纯函数、协议分派、未指派抛错、飞书配置组装、
/// 每次生成读最新配置。
library;

import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';
import 'package:echo_summary/echo_summary.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/services/summary_assembly.dart';

/// 记录通知内容的假通知器。
final class RecordingNotifier implements Notifier {
  final shown = <({String title, String body})>[];

  @override
  Future<void> show({required String title, required String body, String? payload}) async {
    shown.add((title: title, body: body));
  }
}

/// 内存版 LlmConfigRepository（复用文件实现的读写语义，落临时目录）。
///
/// 直接用真实现 + 临时 EchoPaths，测试不依赖文件实现细节之外的行为。
Future<(LlmConfigRepository, Directory)> tempRepo({LlmConfigFile? initial}) async {
  final dir = await Directory.systemTemp.createTemp('summary_assembly_test');
  final paths = EchoPaths(dir);
  final repo = LlmConfigRepository(paths);
  if (initial != null) {
    await repo.save(initial);
  }
  return (repo, dir);
}

LlmConfigFile configWith({
  String providerId = 'p1',
  LlmProtocol protocol = LlmProtocol.anthropic,
  bool enabled = true,
  String baseUrl = 'https://llm.example.com/v1',
  String apiKey = 'sk-test',
  String modelId = 'glm-4.7',
  String? summaryProviderId,
  String? summaryModelId,
  String feishuAppSecret = '',
  String asrApiKey = '',
}) {
  final provider = LlmProviderConfig(
    id: providerId,
    name: '测试供应商',
    protocol: protocol,
    baseUrl: baseUrl,
    apiKey: apiKey,
    enabled: enabled,
    models: [LlmModelEntry(id: modelId, displayName: modelId)],
  );
  return LlmConfigFile(
    providers: [provider],
    assignments: LlmAssignments(
      summaryProviderId: summaryProviderId ?? providerId,
      summaryModelId: summaryModelId ?? modelId,
    ),
    feishuAppSecret: feishuAppSecret,
    asrApiKey: asrApiKey,
  );
}

void main() {
  tearDown(() async {});

  group('resolveLlmConfig', () {
    test('按指派找到供应商与模型，组装 LlmConfig', () {
      final config = resolveLlmConfig(
        config: configWith(),
        providerId: 'p1',
        modelId: 'glm-4.7',
        missingMessage: '未指派',
      );
      expect(config.baseUrl, 'https://llm.example.com/v1');
      expect(config.model, 'glm-4.7');
      expect(config.apiKey, 'sk-test');
    });

    test('未指派（id 空串）抛 SummaryException', () {
      expect(
        () => resolveLlmConfig(
          config: configWith(summaryProviderId: '', summaryModelId: ''),
          providerId: '',
          modelId: '',
          missingMessage: '未指派总结模型',
        ),
        throwsA(isA<SummaryException>().having((e) => e.message, 'message', '未指派总结模型')),
      );
    });

    test('指派的供应商不存在 / 停用 / 模型不在列表，都抛 SummaryException', () {
      void expectThrows(
        LlmConfigFile file, {
        String providerId = 'p1',
        String modelId = 'glm-4.7',
      }) {
        expect(
          () => resolveLlmConfig(
            config: file,
            providerId: providerId,
            modelId: modelId,
            missingMessage: '未指派总结模型',
          ),
          throwsA(isA<SummaryException>()),
        );
      }

      // 供应商不存在。
      expectThrows(configWith(), providerId: 'ghost');
      // 已停用。
      expectThrows(configWith(enabled: false));
      // 模型不在该供应商下。
      expectThrows(configWith(), modelId: 'no-such-model');
    });
  });

  group('DynamicSummaryGenerator', () {
    test('未指派时抛 SummaryException（不触网）', () async {
      final (repo, dir) = await tempRepo(initial: configWith(summaryProviderId: ''));
      addTearDown(() => dir.delete(recursive: true));
      final generator = DynamicSummaryGenerator(llmConfig: repo);
      await expectLater(
        generator.generate(day: DateTime(2026, 10, 12), segments: const []),
        throwsA(isA<SummaryException>().having((e) => e.message, 'message', contains('未指派总结模型'))),
      );
    });

    test('每次生成读当前配置（save 后立即生效，无需重建）', () async {
      final (repo, dir) = await tempRepo(initial: configWith(summaryProviderId: ''));
      addTearDown(() => dir.delete(recursive: true));
      final generator = DynamicSummaryGenerator(llmConfig: repo);
      await expectLater(
        generator.generate(day: DateTime(2026, 10, 12), segments: const []),
        throwsA(isA<SummaryException>()),
      );
      // 指派后同一 generator 实例不再报「未指派」（改报网络错误——端点不可达）。
      await repo.save(configWith(baseUrl: 'https://127.0.0.1:1/v1'));
      await expectLater(
        generator.generate(day: DateTime(2026, 10, 12), segments: const []),
        throwsA(
          isA<SummaryException>().having((e) => e.message, 'message', isNot(contains('未指派'))),
        ),
      );
    });
  });

  group('协议分派（generatorFor / judgeFor）', () {
    test('anthropic → ClaudeSummaryGenerator', () {
      expect(
        generatorFor(const LlmConfig(apiKey: 'k'), LlmProtocol.anthropic),
        isA<ClaudeSummaryGenerator>(),
      );
    });

    test('openaiCompatible → OpenAiCompatibleGenerator', () {
      expect(
        generatorFor(const LlmConfig(apiKey: 'k'), LlmProtocol.openaiCompatible),
        isA<OpenAiCompatibleGenerator>(),
      );
    });

    test('judgeFor 返回的闭包可调用（分派不抛）', () {
      final anthropic = judgeFor(const LlmConfig(apiKey: 'k'), LlmProtocol.anthropic);
      final openai = judgeFor(const LlmConfig(apiKey: 'k'), LlmProtocol.openaiCompatible);
      expect(anthropic, isNotNull);
      expect(openai, isNotNull);
    });
  });

  test('buildFeishuConfig：组装全部字段', () {
    const settings = AppSettings(
      feishuAppId: 'cli_a1',
      feishuReceiveId: 'ou_1',
      feishuReceiveIdType: 'chat_id',
    );
    final config = buildFeishuConfig(settings, 'secret-x');
    expect(config.appId, 'cli_a1');
    expect(config.appSecret, 'secret-x');
    expect(config.receiveId, 'ou_1');
    expect(config.receiveIdType, 'chat_id');
  });

  test('DynamicSummaryPublisher：App Secret 改读 llm.json 根字段', () async {
    final (repo, dir) = await tempRepo();
    addTearDown(() => dir.delete(recursive: true));
    final publisher = DynamicSummaryPublisher(
      loadSettings: () async =>
          const AppSettings(feishuEnabled: true, feishuAppId: 'cli', feishuReceiveId: 'ou'),
      llmConfig: repo,
    );
    await expectLater(
      publisher.publish(title: 't', markdown: 'm'),
      throwsA(isA<SummaryException>()),
      reason: '根字段未配置 App Secret',
    );
    await repo.save(configWith(feishuAppSecret: 'secret-x'));
    // 配了 secret 后走到飞书请求（demo 凭据无效报飞书侧错误），不再是「未配置」。
    await expectLater(
      publisher.publish(title: 't', markdown: 'm'),
      throwsA(isA<SummaryException>().having((e) => e.message, 'message', isNot(contains('未配置')))),
    );
  });

  group('NotifyingSummaryController', () {
    test('失败发通知后原样 rethrow（原始错误不被掩盖）', () async {
      final notifier = RecordingNotifier();
      final controller = NotifyingSummaryController(
        inner: _FailingController(const SummaryException('额度不足')),
        notifier: notifier,
      );
      await expectLater(
        controller.generateNow(DateTime(2026, 10, 12)),
        throwsA(isA<SummaryException>()),
      );
      expect(notifier.shown.single.title, contains('总结失败'));
      expect(notifier.shown.single.body, '额度不足'); // 人话保留
    });

    test('网关 HTML 错误进通知前净化（不出现原文）', () async {
      final notifier = RecordingNotifier();
      final gatewayHtml =
          '<html>\r\n<head><title>504 Gateway Time-out</title></head>\r\n'
          '<body><center><h1>504 Gateway Time-out</h1></center></body></html>';
      final controller = NotifyingSummaryController(
        inner: _FailingController(Exception(gatewayHtml)),
        notifier: notifier,
      );
      await expectLater(controller.generateNow(DateTime(2026, 10, 12)), throwsA(anything));
      expect(notifier.shown.single.body, '总结服务暂时不可用（网络或网关超时），请稍后重试');
      expect(notifier.shown.single.body, isNot(contains('<')));
    });

    test('通知本身失败不影响 rethrow', () async {
      final controller = NotifyingSummaryController(
        inner: _FailingController(StateError('boom')),
        notifier: _ThrowingNotifier(),
      );
      await expectLater(controller.generateNow(DateTime(2026, 10, 12)), throwsA(isA<StateError>()));
    });
  });
}

/// show 永远抛错的通知器（验证通知失败被吞掉）。
final class _ThrowingNotifier implements Notifier {
  @override
  Future<void> show({required String title, required String body, String? payload}) async {
    throw StateError('notification unavailable');
  }
}

/// 生成即抛错的内层总结控制器（驱动 NotifyingSummaryController 失败路径）。
final class _FailingController implements SummaryController {
  _FailingController(this.error);

  final Object error;

  @override
  Future<DailySummary> generateNow(DateTime day) async => throw error;
}
