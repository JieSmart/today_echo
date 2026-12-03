/// 任务意义判定：每段录完后把文字稿（只有文字，不含音频）发给用户配置的
/// 大模型，判断这段对话「是不是正事」，并给出一句话标题。
///
/// 隐私约束：与总结共用同一条线——只发送文字稿（可选附术语表），
/// 绝不读取音频文件或本地路径。
///
/// 输出约定（prompt 强制）：第一行 `yes` / `maybe` / `no` 三选一，
/// 第二行起为不超过 30 字的一句话标题；解析失败按「未定论」处理。
library;

import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:echo_core/echo_core.dart';
import 'package:meta/meta.dart';

import '../summary_exceptions.dart';
import 'claude_sse.dart';
import 'endpoint.dart';

/// 判定链路的日志标签。
const _logTag = '判定';

/// 一次判定的完整结论。
final class TriageDecision {
  const TriageDecision({required this.verdict, this.title, this.note});

  final TriageVerdict verdict;

  /// 大模型给的一句话标题（如「晨会对齐 · 华北大区交付排期」）；
  /// 解析失败或模型未给出时为 null。
  final String? title;

  /// 附注（如重试说明），由调用方填写，模型不产生。
  final String? note;

  /// 解析失败时的兜底：未定论、按「疑似」暂存。
  static final TriageDecision undecided = TriageDecision(verdict: TriageVerdict.unknown);

  TriageDecision copyWith({String? note}) =>
      TriageDecision(verdict: verdict, title: title, note: note ?? this.note);
}

/// 任务意义判定器：基于 Claude 协议（Anthropic Messages API 兼容）接口。
class ClaudeTriageJudge {
  ClaudeTriageJudge({
    required this.config,
    this.temperature = 0,
    this.maxTokens = 128000,
    this.maxRetries = 3,
    this.baseRetryDelay = const Duration(seconds: 2),
    this.requestTimeout = const Duration(seconds: 60),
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
               validateStatus: (_) => true,
             ),
           ) {
    EchoLog.debug(
      _logTag,
      'Claude 判定器就绪：模型 ${config.model} @ ${echoLogOrigin(config.baseUrl)}，'
      'maxTokens $maxTokens',
    );
  }

  /// 大模型连接配置（与总结共用同一个接口与密钥）。
  final LlmConfig config;

  /// 采样温度：判定需要稳定输出，默认 0。
  final double temperature;

  /// 单次请求的 max_tokens。思考型模型的 thinking 块计入同一预算，
  /// 取值过小会导致正文为空（512 时已复现），默认 128000。
  final int maxTokens;
  final int maxRetries;
  final Duration baseRetryDelay;
  final Duration requestTimeout;
  final String anthropicVersion;

  final Future<void> Function(Duration delay) _delayFn;
  final Dio _dio;

  /// 判定提示词（公开给 OpenAI 兼容判定器共用，判定约定不随协议变化）。
  static final String systemPrompt = [
    '你是录音片段的任务意义判定器。用户全天自动录音，每段录完后把文字稿发给你，'
        '你判断这段对话是不是在谈正事。',
    '',
    '判定三选一：',
    '- yes：肯定在谈正事（工作会议、客户沟通、项目讨论、工作电话、面试、谈判等）。',
    '- maybe：疑似正事（有部分工作内容但不确定，或正事闲聊混杂）。',
    '- no：不是正事（闲聊、家常、寒暄、吃饭娱乐安排、无关杂音等）。',
    '',
    '同时为这段对话起一个不超过 20 字的标题，概括主题（如「晨会对齐 · 华北大区交付排期」）。',
    '',
    '输出格式（严格遵守，不要任何其他内容）：',
    '第一行：yes、maybe 或 no',
    '第二行：标题',
  ].join('\n');

  /// 判定一段文字稿。[lines] 为已格式化的行（`[HH:mm:ss] 说话人 N：文本`）。
  ///
  /// [glossary] 为用户术语表，帮助模型理解专有名词。
  /// 网络/服务端错误抛 [SummaryException]（调用方负责重试调度）；
  /// 模型输出不符合格式时不抛错，返回 [TriageDecision.undecided]。
  Future<TriageDecision> judge({
    required List<String> lines,
    List<String> glossary = const [],
  }) async {
    final user = _buildUserPrompt(lines: lines, glossary: glossary);
    EchoLog.debug(
      _logTag,
      '判定开始：${lines.length} 行，术语 ${glossary.length} 条，'
      '提示词 ${user.length} 字',
    );
    var attempt = 0;
    while (true) {
      try {
        final watch = Stopwatch()..start();
        final text = await _completeOnce(user: user);
        final decision = _parse(text);
        echoLog(
          _logTag,
          '判定响应（耗时 ${(watch.elapsedMilliseconds / 1000).toStringAsFixed(1)}s，'
          '结论 ${decision.verdict.name}）',
        );
        if (decision.verdict == TriageVerdict.unknown) {
          EchoLog.warning(_logTag, '判定输出不符合约定格式，按「未定论」处理（${text.length} 字）');
        }
        return decision;
      } on SummaryException catch (error) {
        final retriable = error is SummaryRetriableException;
        if (!retriable || attempt >= maxRetries) {
          EchoLog.error(_logTag, '判定请求失败（第 ${attempt + 1} 次尝试后放弃）', error);
          rethrow;
        }
        EchoLog.warning(_logTag, '判定请求失败，自动重试（第 ${attempt + 1} 次）：${error.message}');
        await _delayFn(baseRetryDelay * (1 << attempt));
        attempt++;
      }
    }
  }

  String _buildUserPrompt({required List<String> lines, required List<String> glossary}) {
    final buffer = StringBuffer();
    if (glossary.isNotEmpty) {
      buffer.writeln('术语表（专有名词参考）：${glossary.join('、')}');
      buffer.writeln();
    }
    buffer.writeln('以下是这段对话的文字稿：');
    buffer.writeln();
    // 截断保护：超长文字稿只取前 6000 行字符，判定不需要全文。
    final joined = lines.join('\n');
    if (joined.length > 6000) {
      EchoLog.warning(_logTag, '判定文字稿超长（${joined.length} 字），截断到 6000 字');
    }
    buffer.write(joined.length > 6000 ? '${joined.substring(0, 6000)}\n……（超长截断）' : joined);
    return buffer.toString();
  }

  Future<String> _completeOnce({required String user}) async {
    final uri = buildEndpoint(config.baseUrl, '/messages');
    echoLog(_logTag, '判定请求发出：模型 ${config.model} @ ${echoLogOrigin(config.baseUrl)}');
    EchoLog.debug(_logTag, '判定请求参数：user ${user.length} 字，max_tokens $maxTokens，流式');
    Response<String> response;
    try {
      response = await _dio.post<String>(
        uri.toString(),
        data: {
          'model': config.model,
          'max_tokens': maxTokens,
          'temperature': temperature,
          // 流式：与总结同因——网关对非流式响应有 60 秒级超时线，
          // 思考型模型判定超长文字稿可能超线被 504 掐断。
          'stream': true,
          'system': systemPrompt,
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
          responseType: ResponseType.plain,
        ),
      );
    } on DioException catch (error) {
      throw _mapDioException(error);
    }
    return _parseResponse(response);
  }

  /// 解析判定输出：第一行 yes/maybe/no，第二行标题。
  @visibleForTesting
  TriageDecision parse(String text) => _parse(text);

  TriageDecision _parse(String text) {
    final lines = text.trim().split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
    if (lines.isEmpty) return TriageDecision.undecided;
    final first = lines.first.toLowerCase();
    final verdict = switch (first) {
      'yes' => TriageVerdict.yes,
      'maybe' => TriageVerdict.maybe,
      'no' => TriageVerdict.no,
      _ => null,
    };
    if (verdict == null) return TriageDecision.undecided;
    final title = lines.length > 1 ? lines[1] : null;
    return TriageDecision(
      verdict: verdict,
      title: (title == null || title.isEmpty || title.length > 40) ? null : title,
    );
  }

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
      // 空内容常见于瞬时网关故障，或思考型模型把 max_tokens 全部耗在
      // thinking 块上（无正文）：按可重试处理，耗尽后由调用方落「疑似」暂存。
      final stopReason = decoded['stop_reason']?.toString() ?? '未知';
      throw SummaryRetriableException('大模型返回了空内容（stop_reason: $stopReason）');
    }
    return text;
  }

  /// 从 SSE 事件流提取正文：error 事件按类型映射异常，空正文按可重试处理
  /// （与非流式路径同因：思考型模型把预算全部耗在 thinking 块上）。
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
      // 空内容常见于瞬时网关故障，或思考型模型把 max_tokens 全部耗在
      // thinking 块上（无正文）：按可重试处理，耗尽后由调用方落「疑似」暂存。
      final stopReason = sse.stopReason ?? '未知';
      throw SummaryRetriableException('大模型返回了空内容（stop_reason: $stopReason）');
    }
    return text;
  }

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
      return SummaryRetriableException('大模型限流（429）：$detail');
    }
    if (status >= 500) {
      return SummaryRetriableException('大模型服务端错误（HTTP $status）：$detail');
    }
    return SummaryException('大模型请求失败（HTTP $status）：$detail');
  }

  SummaryException _errorMessageFrom(dynamic error, int status) {
    final message = error is Map<String, dynamic>
        ? (error['message']?.toString() ?? '')
        : error.toString();
    final detail = message.isEmpty ? 'HTTP $status' : message;
    if (status == 401 || status == 403) {
      return SummaryAuthException('大模型鉴权失败（HTTP $status），请检查 API key：$detail');
    }
    if (status == 429) {
      return SummaryRetriableException('大模型限流（429）：$detail');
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
      return SummaryNetworkException('判定请求超时', error);
    }
    if (error.type == DioExceptionType.badResponse) {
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
