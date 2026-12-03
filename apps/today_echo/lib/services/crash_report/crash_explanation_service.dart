/// 崩溃 AI 归因：选中供应商 → 生成四段大白话原因。
///
/// 供应商优先级：总结指派 → 判定指派 → 第一个启用且 baseUrl/apiKey/模型
/// 齐备的供应商。无配置或用户关闭 AI 解释时返回 null；任何失败只记 warning，
/// 绝不阻断崩溃提示。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart' show LlmConfigRepository;
import 'package:echo_summary/echo_summary.dart';

import 'crash_explanation_prompt.dart';

/// 可注入的补全器工厂（测试注入 fake；生产按协议构造生成器）。
typedef CrashCompleterFactory = LlmTextCompleter Function(LlmConfig config, LlmProtocol protocol);

/// 解析崩溃归因使用的供应商/模型；没有可用配置返回 null。
({LlmConfig config, LlmProtocol protocol})? resolveCrashLlm(LlmConfigFile file) {
  final assignments = file.assignments;
  for (final pair in [
    (assignments.summaryProviderId, assignments.summaryModelId),
    (assignments.judgeProviderId, assignments.judgeModelId),
  ]) {
    final target = _targetFor(file, pair.$1, pair.$2);
    if (target != null) return target;
  }
  for (final provider in file.providers) {
    if (!provider.enabled) continue;
    if (provider.baseUrl.trim().isEmpty || provider.apiKey.trim().isEmpty) continue;
    if (provider.models.isEmpty) continue;
    return (
      config: LlmConfig(
        baseUrl: provider.baseUrl,
        model: provider.models.first.id,
        apiKey: provider.apiKey,
      ),
      protocol: provider.protocol,
    );
  }
  return null;
}

({LlmConfig config, LlmProtocol protocol})? _targetFor(
  LlmConfigFile file,
  String providerId,
  String modelId,
) {
  if (providerId.isEmpty || modelId.isEmpty) return null;
  final provider = file.providerById(providerId);
  if (provider == null || !provider.enabled) return null;
  if (provider.baseUrl.trim().isEmpty || provider.apiKey.trim().isEmpty) return null;
  if (!provider.models.any((model) => model.id == modelId)) return null;
  return (
    config: LlmConfig(baseUrl: provider.baseUrl, model: modelId, apiKey: provider.apiKey),
    protocol: provider.protocol,
  );
}

final class CrashExplanationService {
  CrashExplanationService({
    required this.llmConfig,
    this.enabled,
    CrashCompleterFactory? completerFactory,
  }) : _completerFactory = completerFactory ?? _defaultCompleter;

  final LlmConfigRepository llmConfig;

  /// 设置里的「崩溃后用我的 AI 解释原因」；null = 视为开启。
  final bool Function()? enabled;
  final CrashCompleterFactory _completerFactory;

  /// 生成一次大白话原因；失败/无配置/关闭返回 null。
  Future<String?> explain(CrashReport report) async {
    if (!(enabled?.call() ?? true)) return null;
    LlmConfigFile file;
    try {
      file = await llmConfig.load();
    } catch (error) {
      EchoLog.warning('诊断', '读取大模型配置失败，跳过崩溃 AI 解释：$error');
      return null;
    }
    final target = resolveCrashLlm(file);
    if (target == null) return null;
    final completer = _completerFactory(target.config, target.protocol);
    final watch = Stopwatch()..start();
    try {
      final raw = await completer
          .complete(
            system: buildCrashExplanationSystemPrompt(),
            user: buildCrashExplanationUserPrompt(report),
            maxTokens: 2048,
          )
          .timeout(const Duration(seconds: 40));
      final text = sanitizeAiExplanation(raw);
      if (text.isEmpty) return null;
      EchoLog.info(
        '诊断',
        '崩溃 AI 解释生成完成（${text.length} 字，${watch.elapsedMilliseconds}ms，'
            '模型 ${target.config.model} @ ${echoLogOrigin(target.config.baseUrl)}）',
      );
      return text;
    } catch (error) {
      EchoLog.warning('诊断', '崩溃 AI 解释生成失败：$error');
      return null;
    }
  }
}

LlmTextCompleter _defaultCompleter(LlmConfig config, LlmProtocol protocol) {
  const timeout = Duration(seconds: 30);
  return switch (protocol) {
    LlmProtocol.anthropic => ClaudeSummaryGenerator(
      config: config,
      temperature: 0.2,
      maxTokens: 2048,
      maxRetries: 1,
      requestTimeout: timeout,
    ),
    LlmProtocol.openaiCompatible => OpenAiCompatibleGenerator(
      config: config,
      temperature: 0.2,
      maxTokens: 2048,
      maxRetries: 1,
      requestTimeout: timeout,
    ),
  };
}
