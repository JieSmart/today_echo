/// OpenAI 兼容大模型总结生成器（面向智谱 GLM 等 /chat/completions 接口）。
///
/// 基于 openai_dart 客户端，支持自定义 baseUrl；低 temperature、
/// 429/5xx 指数退避重试（次数与延迟可注入），错误转换为
/// [SummaryException] 子类；超长文字稿自动 map-reduce。
library;

import 'dart:async';

import 'package:echo_core/src/contracts/summary.dart';
import 'package:http/http.dart' as http;
import 'package:openai_dart/openai_dart.dart';

import '../prompt/prompt_builder.dart';
import '../summary_exceptions.dart';

/// [SummaryGenerator] 的 OpenAI 兼容实现。
class OpenAiCompatibleSummaryGenerator implements SummaryGenerator {
  OpenAiCompatibleSummaryGenerator({
    required this.config,
    this.temperature = 0.3,
    this.maxRetries = defaultMaxRetries,
    this.baseRetryDelay = const Duration(seconds: 1),
    this.requestTimeout = const Duration(seconds: 120),
    this.promptBuilder = const PromptBuilder(),
    http.Client? httpClient,
    Future<void> Function(Duration delay)? delayFn,
  }) : _delayFn = delayFn ?? ((duration) => Future<void>.delayed(duration)),
       _client = httpClient;

  /// 大模型连接配置（baseUrl、model、apiKey）。
  final LlmConfig config;

  /// 采样温度：总结需要稳定输出，默认低温度 0.3。
  final double temperature;

  /// 429/5xx 的最大重试次数（不含首次请求）。
  final int maxRetries;

  /// 首次重试的等待时长，之后按 2 的指数倍增长。
  final Duration baseRetryDelay;

  /// 单次请求超时。
  final Duration requestTimeout;

  /// 默认最大重试次数。
  static const int defaultMaxRetries = 3;

  /// 提示词构建器（可注入，便于测试）。
  final PromptBuilder promptBuilder;
  final Future<void> Function(Duration delay) _delayFn;
  final http.Client? _client;

  @override
  Future<String> generate({
    required DateTime day,
    required List<SummaryInputSegment> segments,
    List<String> glossary = const [],
  }) async {
    final plan = promptBuilder.plan(day: day, segments: segments, glossary: glossary);

    if (!plan.needsMapReduce) {
      return _completeWithRetry(system: plan.system, user: plan.singleUser);
    }

    final partials = <String>[];
    for (final mapUser in plan.mapUsers) {
      partials.add(await _completeWithRetry(system: plan.system, user: mapUser));
    }
    final reduceUser = promptBuilder.buildReduceUserPrompt(day: day, partialSummaries: partials);
    return _completeWithRetry(system: plan.system, user: reduceUser);
  }

  /// 发起一次补全请求，带指数退避重试与错误映射。
  Future<String> _completeWithRetry({required String system, required String user}) async {
    var attempt = 0;
    while (true) {
      try {
        return await _completeOnce(system: system, user: user);
      } on SummaryException catch (error) {
        final retriable = error is _RetriableSummaryException;
        if (!retriable || attempt >= maxRetries) rethrow;
        await _delayFn(baseRetryDelay * (1 << attempt));
        attempt++;
      }
    }
  }

  Future<String> _completeOnce({required String system, required String user}) async {
    final client = OpenAIClient(
      config: OpenAIConfig(
        baseUrl: config.baseUrl,
        authProvider: ApiKeyProvider(config.apiKey),
        retryPolicy: const RetryPolicy(maxRetries: 0),
        timeout: requestTimeout,
      ),
      httpClient: _client,
    );

    final ChatCompletion response;
    try {
      response = await client.chat.completions.create(
        ChatCompletionCreateRequest(
          model: config.model,
          messages: [ChatMessage.system(system), ChatMessage.user(user)],
          temperature: temperature,
        ),
      );
    } on ApiException catch (error) {
      throw _mapApiException(error);
    } on ParseException catch (error) {
      throw SummaryResponseFormatException('大模型返回的内容无法解析', error);
    } on ConnectionException catch (error) {
      throw SummaryNetworkException('连接大模型服务失败，请检查网络', error);
    } on RequestTimeoutException catch (error) {
      throw SummaryNetworkException('大模型请求超时', error);
    }

    final content = response.text;
    if (content == null || content.trim().isEmpty) {
      throw const SummaryResponseFormatException('大模型返回了空内容');
    }
    return content.trim();
  }

  /// 把 openai_dart 的 [ApiException] 按状态码映射为本包异常。
  ///
  /// 429/5xx 标记为可重试，401/403 等鉴权失败不重试。
  SummaryException _mapApiException(ApiException error) {
    final status = error.statusCode;
    final detail = error.message.isEmpty ? 'HTTP $status' : error.message;
    if (status == 401 || status == 403) {
      return SummaryAuthException('大模型鉴权失败（HTTP $status），请检查 API key：$detail', error);
    }
    if (status == 429) {
      return _RetriableSummaryException('大模型限流（429），请稍后重试：$detail', error);
    }
    if (status == 402) {
      return SummaryQuotaException('大模型额度不足（402）：$detail', error);
    }
    if (status >= 500) {
      return _RetriableSummaryException('大模型服务端错误（HTTP $status）：$detail', error);
    }
    return SummaryException('大模型请求失败（HTTP $status）：$detail', error);
  }
}

/// 内部标记：需要指数退避重试的异常（429 / 5xx）。
class _RetriableSummaryException extends SummaryException {
  const _RetriableSummaryException(super.message, [super.cause]);
}
