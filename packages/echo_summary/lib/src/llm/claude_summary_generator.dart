/// Claude 协议（Anthropic Messages API 兼容）大模型总结生成器。
///
/// 用 dio 直连 `POST /v1/messages`（面向智谱 GLM 的 Anthropic 兼容端点与
/// Claude 协议聚合网关），支持自定义 baseUrl；请求走 SSE 流式（思考型模型
/// 生成全天总结常超过网关 60 秒的非流式超时线，流式增量保活连接，见
/// [claude_sse.dart]）；低 temperature、429/5xx 指数退避重试（次数与延迟
/// 可注入），错误转换为 [SummaryException] 子类；超长文字稿自动 map-reduce。
/// 鉴权同时携带 `x-api-key`（Anthropic 原生）与 `Authorization: Bearer`
/// （多数兼容网关接受 Bearer）。
library;

import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:echo_core/echo_core.dart';

import '../prompt/prompt_builder.dart';
import '../summary_exceptions.dart';
import 'claude_sse.dart';
import 'endpoint.dart';

/// 总结链路的日志标签。
const _logTag = '总结';

/// [SummaryGenerator] 的 Claude 协议实现。
class ClaudeSummaryGenerator implements SummaryGenerator, LlmTextCompleter {
  ClaudeSummaryGenerator({
    required this.config,
    this.temperature = 0.3,
    this.maxTokens = defaultMaxTokens,
    this.maxRetries = defaultMaxRetries,
    this.baseRetryDelay = const Duration(seconds: 1),
    this.requestTimeout = const Duration(seconds: 120),
    this.promptBuilder = const PromptBuilder(),
    this.anthropicVersion = '2023-06-01',
    Dio? dio,
    Future<void> Function(Duration delay)? delayFn,
  }) : _delayFn = delayFn ?? ((duration) => Future<void>.delayed(duration)),
       _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: requestTimeout,
               receiveTimeout: requestTimeout,
               validateStatus: (_) => true, // 状态码统一在本类内映射
             ),
           ) {
    EchoLog.debug(
      _logTag,
      'Claude 生成器就绪：模型 ${config.model} @ ${echoLogOrigin(config.baseUrl)}，'
      'maxTokens $maxTokens，重试 $maxRetries 次',
    );
  }

  /// 大模型连接配置（baseUrl、model、apiKey）。
  final LlmConfig config;

  /// 采样温度：总结需要稳定输出，默认低温度 0.3。
  final double temperature;

  /// 单次请求的 max_tokens 上限。
  final int maxTokens;

  /// 429/5xx 的最大重试次数（不含首次请求）。
  final int maxRetries;

  /// 首次重试的等待时长，之后按 2 的指数倍增长。
  final Duration baseRetryDelay;

  /// 单次请求超时。流式请求下是「相邻两次收到数据之间的间隔」：
  /// 增量事件持续到达时不断重置，生成全程可以远超该值。
  final Duration requestTimeout;

  /// 提示词构建器（可注入，便于测试）。
  final PromptBuilder promptBuilder;

  /// `anthropic-version` 请求头的取值。
  final String anthropicVersion;

  /// 默认 max_tokens（Anthropic 协议必填）。
  ///
  /// 思考型模型会先消耗 thinking 预算，预算给少了正文可能为空；给足 128000，
  /// 端点拒绝该上限时自动降级到 [fallbackMaxTokens] 重试一次。
  static const int defaultMaxTokens = 128000;

  /// 端点不接受 128000 时的降级上限。
  static const int fallbackMaxTokens = 8192;

  /// 默认最大重试次数。
  static const int defaultMaxRetries = 3;

  final Future<void> Function(Duration delay) _delayFn;
  final Dio _dio;

  @override
  Future<String> generate({
    required DateTime day,
    required List<SummaryInputSegment> segments,
    List<String> glossary = const [],
  }) async {
    final watch = Stopwatch()..start();
    final plan = promptBuilder.plan(day: day, segments: segments, glossary: glossary);
    EchoLog.debug(
      _logTag,
      '总结开始：${day.year}-${day.month}-${day.day}，${segments.length} 个片段，'
      '术语 ${glossary.length} 条，提示词 ${plan.needsMapReduce ? 'map-reduce' : '单次'}',
    );

    if (!plan.needsMapReduce) {
      final text = await _completeWithRetry(system: plan.system, user: plan.singleUser);
      EchoLog.debug(_logTag, '总结完成：正文 ${text.length} 字（总耗时 ${watch.elapsedMilliseconds}ms）');
      return text;
    }

    EchoLog.debug(_logTag, '总结进入 map 阶段：${plan.mapUsers.length} 块');
    final partials = <String>[];
    for (var i = 0; i < plan.mapUsers.length; i++) {
      final part = await _completeWithRetry(system: plan.system, user: plan.mapUsers[i]);
      partials.add(part);
      EchoLog.debug(_logTag, 'map 片段 ${i + 1}/${plan.mapUsers.length} 完成（局部摘要 ${part.length} 字）');
    }
    final reduceUser = promptBuilder.buildReduceUserPrompt(day: day, partialSummaries: partials);
    EchoLog.debug(_logTag, '总结进入 reduce 阶段（合并 ${partials.length} 份局部摘要）');
    final text = await _completeWithRetry(system: plan.system, user: reduceUser);
    EchoLog.debug(
      _logTag,
      '总结完成：正文 ${text.length} 字（map-reduce，总耗时 ${watch.elapsedMilliseconds}ms）',
    );
    return text;
  }

  @override
  Future<String> complete({required String system, required String user, int? maxTokens}) {
    EchoLog.debug(
      _logTag,
      '单次补全请求：system ${system.length} 字，user ${user.length} 字，'
      '预算 ${maxTokens ?? this.maxTokens}',
    );
    return _completeWithRetry(system: system, user: user, budget: maxTokens);
  }

  /// 发起一次补全请求，带指数退避重试与错误映射。
  Future<String> _completeWithRetry({
    required String system,
    required String user,
    int? budget,
  }) async {
    var attempt = 0;
    while (true) {
      try {
        final watch = Stopwatch()..start();
        final text = await _completeOnceWithBudget(
          system: system,
          user: user,
          budget: budget ?? maxTokens,
        );
        echoLog(
          _logTag,
          '大模型响应（耗时 ${(watch.elapsedMilliseconds / 1000).toStringAsFixed(1)}s，'
          '正文 ${text.length} 字）',
        );
        return text;
      } on SummaryException catch (error) {
        final retriable = error is SummaryRetriableException;
        if (!retriable || attempt >= maxRetries) {
          EchoLog.error(_logTag, '总结请求失败（第 ${attempt + 1} 次尝试后放弃）', error);
          rethrow;
        }
        EchoLog.warning(_logTag, '总结请求失败，自动重试（第 ${attempt + 1} 次）：${error.message}');
        await _delayFn(baseRetryDelay * (1 << attempt));
        attempt++;
      }
    }
  }

  /// 发起一次补全请求：端点拒绝当前 max_tokens 上限时降级重试一次。
  Future<String> _completeOnceWithBudget({
    required String system,
    required String user,
    required int budget,
  }) async {
    try {
      return await _completeOnce(system: system, user: user, budget: budget);
    } on SummaryException catch (error) {
      final rejectedBudget =
          budget > fallbackMaxTokens &&
          (error.message.contains('max_tokens') || error.message.contains('max tokens'));
      if (!rejectedBudget) {
        rethrow;
      }
      EchoLog.warning(_logTag, '端点拒绝 max_tokens=$budget，降级到 $fallbackMaxTokens 重试');
      return _completeOnce(system: system, user: user, budget: fallbackMaxTokens);
    }
  }

  Future<String> _completeOnce({
    required String system,
    required String user,
    required int budget,
  }) async {
    final uri = buildEndpoint(config.baseUrl, '/messages');
    echoLog(_logTag, '总结请求发出：模型 ${config.model} @ ${echoLogOrigin(config.baseUrl)}');
    EchoLog.debug(
      _logTag,
      '请求参数：system ${system.length} 字，user ${user.length} 字，'
      'max_tokens $budget，temperature $temperature，流式',
    );
    Response<String> response;
    try {
      response = await _dio.post<String>(
        uri.toString(),
        data: {
          'model': config.model,
          'max_tokens': budget,
          'temperature': temperature,
          // 流式：思考型模型生成全天总结常超过网关对非流式响应的 60 秒
          // 超时线（整包等待被 504 掐断），增量事件让连接保活。
          'stream': true,
          'system': system,
          'messages': [
            {'role': 'user', 'content': user},
          ],
        },
        options: Options(
          headers: {
            'content-type': 'application/json',
            'anthropic-version': anthropicVersion,
            'x-api-key': config.apiKey,
            'authorization': 'Bearer ${config.apiKey}',
          },
          responseType: ResponseType.plain, // 响应统一按文本收，解析在本类内做
        ),
      );
    } on DioException catch (error) {
      throw _mapDioException(error);
    }
    return _parseResponse(response);
  }

  /// 解析 Claude 协议响应：流式走 SSE 事件拼接，否则 `content` 数组里 text 块拼接。
  String _parseResponse(Response<String> response) {
    final body = response.data ?? '';
    final status = response.statusCode ?? 0;
    if (status < 200 || status >= 300) {
      throw _mapErrorBody(status, body);
    }
    if (looksLikeClaudeSse(body)) {
      return _textFromSse(body);
    }

    final dynamic decoded = _decodeJson(body);
    if (decoded is! Map<String, dynamic>) {
      throw SummaryResponseFormatException('大模型返回的内容无法解析', body);
    }
    if (decoded['type'] == 'error' || decoded.containsKey('error')) {
      throw _errorMessageFrom(decoded['error'], status);
    }
    final content = decoded['content'];
    if (content is! List) {
      throw const SummaryResponseFormatException('大模型响应缺少 content 数组');
    }
    final text = [
      for (final block in content)
        if (block is Map<String, dynamic> && block['type'] == 'text')
          (block['text'] as String?) ?? '',
    ].join().trim();
    if (text.isEmpty) {
      throw const SummaryResponseFormatException('大模型返回了空内容');
    }
    return text;
  }

  /// 从 SSE 事件流提取正文：error 事件按类型映射异常，空正文报格式错误。
  String _textFromSse(String body) {
    final sse = parseClaudeSseBody(body);
    if (sse.errorMessage != null) {
      final type = sse.errorType ?? '';
      final message = '大模型流式响应报错（$type）：${sse.errorMessage}';
      if (type.contains('overloaded') || type.contains('rate_limit') || type.contains('api')) {
        throw SummaryRetriableException(message);
      }
      if (type.contains('authentication') || type.contains('permission')) {
        throw SummaryAuthException(message);
      }
      throw SummaryException(message);
    }
    final text = sse.text.trim();
    if (text.isEmpty) {
      throw const SummaryResponseFormatException('大模型返回了空内容');
    }
    return text;
  }

  /// 宽松 JSON 解析：非 JSON（如 HTML 页面）时给出可操作的 baseUrl 提示。
  dynamic _decodeJson(String body) {
    try {
      return jsonDecode(body);
    } on FormatException {
      final trimmed = body.trimLeft();
      if (trimmed.startsWith('<')) {
        throw SummaryResponseFormatException(
          '大模型返回了网页而不是 JSON，baseUrl 可能配置错误'
          '（应指向 Claude 协议 API 根地址，需带 /v1）',
          trimmed.length > 200 ? trimmed.substring(0, 200) : trimmed,
        );
      }
      throw SummaryResponseFormatException(
        '大模型返回的内容无法解析',
        body.length > 200 ? body.substring(0, 200) : body,
      );
    }
  }

  /// 把非 2xx 的错误响应体（`{"error": {...}}` 或裸文本）映射为异常。
  SummaryException _mapErrorBody(int status, String body) {
    final dynamic decoded = _tryDecode(body);
    if (decoded is Map<String, dynamic>) {
      final error = decoded['error'];
      if (error != null) {
        return _errorMessageFrom(error, status);
      }
    }
    final detail = body.trim().isEmpty ? 'HTTP $status' : body.trim();
    if (status == 401 || status == 403) {
      return SummaryAuthException('大模型鉴权失败（HTTP $status），请检查 API key：$detail');
    }
    if (status == 429) {
      return SummaryRetriableException('大模型限流（429），请稍后重试：$detail');
    }
    if (status == 402) {
      return SummaryQuotaException('大模型额度不足（402）：$detail');
    }
    if (status >= 500) {
      return SummaryRetriableException('大模型服务端错误（HTTP $status）：$detail');
    }
    return SummaryException('大模型请求失败（HTTP $status）：$detail');
  }

  /// 从 `error` 字段（对象或字符串）提取 message，并按状态码定级。
  SummaryException _errorMessageFrom(dynamic error, int status) {
    final message = error is Map<String, dynamic>
        ? (error['message']?.toString() ?? '')
        : error.toString();
    final detail = message.isEmpty ? 'HTTP $status' : message;
    if (status == 401 || status == 403) {
      return SummaryAuthException('大模型鉴权失败（HTTP $status），请检查 API key：$detail');
    }
    if (status == 429) {
      return SummaryRetriableException('大模型限流（429），请稍后重试：$detail');
    }
    if (status == 402) {
      return SummaryQuotaException('大模型额度不足（402）：$detail');
    }
    if (status >= 500) {
      return SummaryRetriableException('大模型服务端错误（HTTP $status）：$detail');
    }
    return SummaryException('大模型请求失败（HTTP $status）：$detail');
  }

  SummaryException _mapDioException(DioException error) {
    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout) {
      return SummaryNetworkException('大模型请求超时', error);
    }
    if (error.type == DioExceptionType.badResponse) {
      // validateStatus 已放行全部状态码，理论上不会走到；兜底按状态码映射。
      return _mapErrorBody(error.response?.statusCode ?? 0, error.response?.data?.toString() ?? '');
    }
    return SummaryNetworkException('连接大模型服务失败，请检查网络', error);
  }

  static dynamic _tryDecode(String body) {
    try {
      return jsonDecode(body);
    } on FormatException {
      return null;
    }
  }
}
