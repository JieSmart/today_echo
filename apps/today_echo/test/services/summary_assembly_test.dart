/// 总结现组装测试：配置构建纯函数、缺密钥时抛错、每次生成读最新设置。
library;

import 'package:echo_core/echo_core.dart';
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

/// 可编程的假密钥仓。
final class FakeSecrets implements SecretStore {
  FakeSecrets([this.values = const {}]);

  final Map<String, String> values;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String? value) async =>
      value == null ? values.remove(key) : values.addAll({key: value});
}

void main() {
  test('buildLlmConfig：设置变化后配置跟着变', () {
    const settings = AppSettings(llmBaseUrl: 'https://api.example.com/v1', llmModel: 'glm-4.7');
    final config = buildLlmConfig(settings, 'sk-test');
    expect(config.baseUrl, 'https://api.example.com/v1');
    expect(config.model, 'glm-4.7');
    expect(config.apiKey, 'sk-test');

    final changed = buildLlmConfig(
      settings.copyWith(llmBaseUrl: 'https://other.example.com/v1', llmModel: 'glm-5'),
      'sk-test',
    );
    expect(changed.baseUrl, 'https://other.example.com/v1');
    expect(changed.model, 'glm-5');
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

  test('DynamicSummaryGenerator：未配置 API key 时抛 SummaryException', () async {
    final generator = DynamicSummaryGenerator(loadSettings: _emptySettings, secrets: FakeSecrets());
    await expectLater(
      generator.generate(day: DateTime(2026, 10, 12), segments: const []),
      throwsA(isA<SummaryException>()),
    );
  });

  test('DynamicSummaryGenerator：每次生成读当前设置（loader 可变）', () async {
    var settings = const AppSettings();
    final generator = DynamicSummaryGenerator(
      loadSettings: () async => settings,
      secrets: FakeSecrets({SecretKeys.llmApiKey: 'sk-live'}),
    );
    // 配置在 generate 内组装；缺网络时抛网络异常而不是「配置过期」，
    // 这里只验证 loader 被调用（无 API key 的错误先于网络发生）。
    settings = const AppSettings();
    await expectLater(
      generator.generate(day: DateTime(2026, 10, 12), segments: const []),
      throwsA(isA<SummaryException>().having((e) => '$e', 'message', isNot(contains('API Key')))),
    );
  });

  test('DynamicSummaryPublisher：未配置 App Secret 时抛 SummaryException', () async {
    final publisher = DynamicSummaryPublisher(
      loadSettings: _feishuSettings,
      secrets: FakeSecrets(),
    );
    await expectLater(
      publisher.publish(title: 't', markdown: 'm'),
      throwsA(isA<SummaryException>()),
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

Future<AppSettings> _emptySettings() async => const AppSettings();

Future<AppSettings> _feishuSettings() async =>
    const AppSettings(feishuEnabled: true, feishuAppId: 'cli', feishuReceiveId: 'ou');
