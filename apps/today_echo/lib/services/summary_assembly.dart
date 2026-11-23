/// 每日总结依赖的「现组装」：每次生成时按当前 LLM 供应商域配置构建
/// 生成器 / 发布器。
///
/// 配置统一来自 `LlmConfigRepository`（数据根下 `config/llm.json`）：按指派
/// （assignments.summaryProviderId / summaryModelId）找到启用的供应商与模型，
/// 再按协议分派 Claude / OpenAI 兼容实现。设置页改供应商、改指派后立即生效，
/// 不需要重启 App 或重建服务——代价只是每次生成多读一次配置文件（低频操作，
/// 可忽略）。
library;

import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';
import 'package:echo_summary/echo_summary.dart';

import 'summary_error_sanitizer.dart';

/// 读取当前设置的函数形态（飞书推送仍需设置表单字段）。
typedef SettingsLoader = Future<AppSettings> Function();

/// 纯函数：按指派从配置中找到「供应商 + 模型」，组装大模型连接配置。
///
/// 找不到（未指派 / 供应商不存在 / 未启用 / 模型不在该供应商下）抛
/// [SummaryException]，文案与旧「未配置」语义一致。
LlmConfig resolveLlmConfig({
  required LlmConfigFile config,
  required String providerId,
  required String modelId,
  required String missingMessage,
}) {
  if (providerId.isEmpty || modelId.isEmpty) {
    throw SummaryException(missingMessage);
  }
  final provider = config.providerById(providerId);
  if (provider == null || !provider.enabled) {
    throw SummaryException(missingMessage);
  }
  LlmModelEntry? model;
  for (final entry in provider.models) {
    if (entry.id == modelId) {
      model = entry;
      break;
    }
  }
  if (model == null) {
    throw SummaryException(missingMessage);
  }
  return LlmConfig(baseUrl: provider.baseUrl, model: model.id, apiKey: provider.apiKey);
}

/// 纯函数：由设置与 App Secret 组装飞书配置（每次推送时现调用）。
FeishuConfig buildFeishuConfig(AppSettings settings, String appSecret) => FeishuConfig(
  appId: settings.feishuAppId,
  appSecret: appSecret,
  receiveId: settings.feishuReceiveId,
  receiveIdType: settings.feishuReceiveIdType,
);

/// 按协议分派总结生成器（Claude / OpenAI 兼容）。
SummaryGenerator generatorFor(LlmConfig config, LlmProtocol protocol) => switch (protocol) {
  LlmProtocol.anthropic => ClaudeSummaryGenerator(config: config),
  LlmProtocol.openaiCompatible => OpenAiCompatibleGenerator(config: config),
};

/// 按协议分派任务意义判定器（Claude / OpenAI 兼容）。
/// 按协议分派任务意义判定器（Claude / OpenAI 兼容），返回判定闭包。
Future<TriageDecision> Function({required List<String> lines, List<String> glossary}) judgeFor(
  LlmConfig config,
  LlmProtocol protocol,
) {
  // 两个判定器类没有公共接口（契约未收敛），闭包统一签名。
  return switch (protocol) {
    LlmProtocol.anthropic => ClaudeTriageJudge(config: config).judge,
    LlmProtocol.openaiCompatible => OpenAiCompatibleTriageJudge(config: config).judge,
  };
}

/// 每次生成时现组装的 [SummaryGenerator]。
///
/// 未指派总结供应商 / 模型，或指派对象已失效时抛 [SummaryException]。
final class DynamicSummaryGenerator implements SummaryGenerator {
  const DynamicSummaryGenerator({required this.llmConfig});

  final LlmConfigRepository llmConfig;

  @override
  Future<String> generate({
    required DateTime day,
    required List<SummaryInputSegment> segments,
    List<String> glossary = const [],
  }) async {
    final file = await llmConfig.load();
    final llm = resolveLlmConfig(
      config: file,
      providerId: file.assignments.summaryProviderId,
      modelId: file.assignments.summaryModelId,
      missingMessage: '未指派总结模型，请先在设置中选择大模型供应商与模型',
    );
    final generator = generatorFor(llm, _protocolOf(file, file.assignments.summaryProviderId));
    return generator.generate(day: day, segments: segments, glossary: glossary);
  }
}

/// 每次推送时现组装的 [SummaryPublisher]。
///
/// 未启用飞书或缺 App Secret 时抛 [SummaryException]；DailySummaryService
/// 只在 settings.feishuEnabled 时调用，异常由其捕获并写进通知。
final class DynamicSummaryPublisher implements SummaryPublisher {
  const DynamicSummaryPublisher({required this.loadSettings, required this.llmConfig});

  final SettingsLoader loadSettings;
  final LlmConfigRepository llmConfig;

  @override
  Future<String> publish({required String title, required String markdown}) async {
    final settings = await loadSettings();
    final file = await llmConfig.load();
    final appSecret = file.feishuAppSecret;
    if (appSecret.isEmpty) {
      throw const SummaryException('飞书已启用但未配置 App Secret');
    }
    final publisher = FeishuSummaryPublisher(config: buildFeishuConfig(settings, appSecret));
    return publisher.publish(title: title, markdown: markdown);
  }
}

/// 查配置里某供应商的协议；供应商不存在时按 Anthropic 兜底（调用方已先校验
/// 供应商存在，此处只防指派在保存后被并发改掉的窄窗口）。
LlmProtocol _protocolOf(LlmConfigFile file, String providerId) =>
    file.providerById(providerId)?.protocol ?? LlmProtocol.anthropic;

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
