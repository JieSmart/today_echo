/// 每日总结依赖的「现组装」：每次生成时按当前设置与密钥构建生成器 / 发布器。
///
/// 设置页改 baseUrl / 模型名 / 飞书配置、密钥更新后立即生效，不需要重启 App
/// 或重建服务 —— 代价只是每次生成多读一次设置与密钥（低频操作，可忽略）。
library;

import 'package:echo_core/echo_core.dart';
import 'package:echo_summary/echo_summary.dart';

import 'summary_error_sanitizer.dart';

typedef SettingsLoader = Future<AppSettings> Function();

/// 纯函数：由设置与 API key 组装大模型配置（每次生成时现调用）。
LlmConfig buildLlmConfig(AppSettings settings, String apiKey) =>
    LlmConfig(baseUrl: settings.llmBaseUrl, model: settings.llmModel, apiKey: apiKey);

/// 纯函数：由设置与 App Secret 组装飞书配置（每次推送时现调用）。
FeishuConfig buildFeishuConfig(AppSettings settings, String appSecret) => FeishuConfig(
  appId: settings.feishuAppId,
  appSecret: appSecret,
  receiveId: settings.feishuReceiveId,
  receiveIdType: settings.feishuReceiveIdType,
);

/// 每次生成时现组装的 [SummaryGenerator]。
final class DynamicSummaryGenerator implements SummaryGenerator {
  const DynamicSummaryGenerator({required this.loadSettings, required this.secrets});

  final SettingsLoader loadSettings;
  final SecretStore secrets;

  @override
  Future<String> generate({
    required DateTime day,
    required List<SummaryInputSegment> segments,
    List<String> glossary = const [],
  }) async {
    final settings = await loadSettings();
    final apiKey = await secrets.read(SecretKeys.llmApiKey);
    if (apiKey == null || apiKey.isEmpty) {
      throw const SummaryException('未配置大模型 API Key，请先在设置中填写');
    }
    final generator = ClaudeSummaryGenerator(config: buildLlmConfig(settings, apiKey));
    return generator.generate(day: day, segments: segments, glossary: glossary);
  }
}

/// 每次推送时现组装的 [SummaryPublisher]。
///
/// 未启用飞书或缺 App Secret 时抛 [SummaryException]；DailySummaryService
/// 只在 settings.feishuEnabled 时调用，异常由其捕获并写进通知。
final class DynamicSummaryPublisher implements SummaryPublisher {
  const DynamicSummaryPublisher({required this.loadSettings, required this.secrets});

  final SettingsLoader loadSettings;
  final SecretStore secrets;

  @override
  Future<String> publish({required String title, required String markdown}) async {
    final settings = await loadSettings();
    final appSecret = await secrets.read(SecretKeys.feishuAppSecret);
    if (appSecret == null || appSecret.isEmpty) {
      throw const SummaryException('飞书已启用但未配置 App Secret');
    }
    final publisher = FeishuSummaryPublisher(config: buildFeishuConfig(settings, appSecret));
    return publisher.publish(title: title, markdown: markdown);
  }
}

/// 总结控制器的安全包装：生成失败时发一条系统通知再抛出，避免静默失败
/// （调度器与托盘菜单等调用方各自决定如何处理异常）。
final class NotifyingSummaryController implements SummaryController {
  const NotifyingSummaryController({required this.inner, required this.notifier});

  final SummaryController inner;
  final Notifier notifier;

  @override
  Future<DailySummary> generateNow(DateTime day) async {
    try {
      return await inner.generateNow(day);
    } on Object catch (error) {
      // 通知只是提醒，失败不能掩盖原始错误；文案与错误页走同一净化
      //（504 网关 HTML 等技术垃圾不进通知，BACKLOG 2026-10-21）。
      try {
        await notifier.show(title: '今日回响 · 总结失败', body: sanitizeSummaryError('$error'));
      } catch (_) {
        // 忽略通知失败。
      }
      rethrow;
    }
  }
}
