/// LLM 供应商域的客户端实现：模型列表拉取与连接测试。
///
/// 实现 echo_core 契约 [ModelListFetcher] 与 [ConnectionTester]，双协议分派：
/// - Anthropic：`GET /v1/models`（头 `x-api-key` + `anthropic-version`）、
///   连接测试发最小 `/v1/messages`（max_tokens 8、单条 user「ping」）；
/// - OpenAI 兼容：`GET /v1/models`（头 `Authorization: Bearer`）、连接测试发
///   最小 `/v1/chat/completions`（同参数、非流式）。
///
/// 全部失败统一抛 [LlmConnectionException]（人话 message，带 statusCode）；
/// 请求超时 30 秒。dio 实例自建（构建方式对齐 claude_summary_generator），
/// 测试可注入 dio（自定义 adapter）。
///
/// 隐私约束：只发送配置信息与一句「ping」，绝不读取音频文件。
library;

import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:echo_core/echo_core.dart';

import 'endpoint.dart';

/// 模型目录与连接测试的日志标签。
const _logTag = '配置';

/// [ModelListFetcher] 与 [ConnectionTester] 的双协议实现。
final class LlmModelCatalog implements ModelListFetcher, ConnectionTester {
  LlmModelCatalog({
    this.requestTimeout = const Duration(seconds: 30),
    this.anthropicVersion = '2023-06-01',
    Dio? dio,
  }) : _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: requestTimeout,
               receiveTimeout: requestTimeout,
               validateStatus: (_) => true, // 状态码统一在本类内映射
             ),
           );

  /// 单次请求超时（模型列表与连接测试都是轻请求，30 秒足够）。
  final Duration requestTimeout;

  /// `anthropic-version` 请求头的取值。
  final String anthropicVersion;

  final Dio _dio;

  @override
  Future<List<LlmModelEntry>> fetchModels({
    required String baseUrl,
    required String apiKey,
    required LlmProtocol protocol,
  }) async {
    final uri = buildEndpoint(baseUrl, '/models');
    echoLog(_logTag, '拉取模型列表 @ ${echoLogOrigin(baseUrl)}');
    EchoLog.debug(_logTag, '模型列表请求：协议 ${protocol.name}');
    final watch = Stopwatch()..start();
    Response<String> response;
    try {
      response = await _dio.get<String>(
        uri.toString(),
        options: Options(headers: _authHeaders(protocol, apiKey), responseType: ResponseType.plain),
      );
    } on DioException catch (error) {
      EchoLog.error(_logTag, '拉取模型列表请求失败（${error.type.name}）', error);
      throw _mapDioException(error, '拉取模型列表失败');
    }
    final body = response.data ?? '';
    final status = response.statusCode ?? 0;
    if (status < 200 || status >= 300) {
      throw _errorFor(status, body, '拉取模型列表失败');
    }
    final models = _parseModelList(body);
    EchoLog.debug(_logTag, '模型列表获取成功：${models.length} 个模型（${watch.elapsedMilliseconds}ms）');
    return models;
  }

  /// 解析 `{"data": [{"id": ...}]}` 为模型条目（displayName 填 id，
  /// contextLength / reasoningNote 端点不提供，留空）。
  List<LlmModelEntry> _parseModelList(String body) {
    final dynamic decoded = _decodeJson(body, '拉取模型列表失败');
    if (decoded is! Map<String, dynamic> || decoded['data'] is! List) {
      EchoLog.error(_logTag, '模型列表响应缺少 data 数组');
      throw const LlmConnectionException('模型列表响应缺少 data 数组');
    }
    return [
      for (final item in decoded['data'] as List)
        if (item is Map<String, dynamic> && item['id'] is String)
          LlmModelEntry(id: item['id'] as String, displayName: item['id'] as String),
    ];
  }

  @override
  Future<void> testConnection({
    required String baseUrl,
    required String apiKey,
    required LlmProtocol protocol,
    required String modelId,
  }) async {
    echoLog(_logTag, '连接测试 @ ${echoLogOrigin(baseUrl)}（$modelId）');
    final watch = Stopwatch()..start();
    final uri = buildEndpoint(
      baseUrl,
      protocol == LlmProtocol.anthropic ? '/messages' : '/chat/completions',
    );
    final body = {
      'model': modelId,
      'max_tokens': 8,
      'stream': false,
      'messages': [
        {'role': 'user', 'content': 'ping'},
      ],
    };
    Response<String> response;
    try {
      response = await _dio.post<String>(
        uri.toString(),
        data: body,
        options: Options(headers: _authHeaders(protocol, apiKey), responseType: ResponseType.plain),
      );
    } on DioException catch (error) {
      EchoLog.error(_logTag, '连接测试请求失败（${error.type.name}）', error);
      throw _mapDioException(error, '连接测试失败');
    }
    final status = response.statusCode ?? 0;
    if (status < 200 || status >= 300) {
      throw _errorFor(status, response.data ?? '', '连接测试失败');
    }
    EchoLog.debug(_logTag, '连接测试成功（${watch.elapsedMilliseconds}ms）');
  }

  /// 协议对应的鉴权头（Anthropic 用 x-api-key + anthropic-version；
  /// OpenAI 兼容只用 Bearer）。
  Map<String, String> _authHeaders(LlmProtocol protocol, String apiKey) => {
    'content-type': 'application/json',
    if (protocol == LlmProtocol.anthropic) ...{
      'x-api-key': apiKey,
      'anthropic-version': anthropicVersion,
    } else
      'authorization': 'Bearer $apiKey',
  };

  /// 非 2xx 响应体 → [LlmConnectionException]（错误对象取 message，裸文本截断；
  /// key 形态字符串打码，见 [maskKeyLike]）。
  LlmConnectionException _errorFor(int status, String body, String action) {
    String detail = 'HTTP $status';
    final dynamic decoded = _tryDecode(body);
    if (decoded is Map<String, dynamic>) {
      final error = decoded['error'];
      if (error is Map<String, dynamic> && error['message'] != null) {
        detail = error['message'].toString();
      } else if (error is String && error.isNotEmpty) {
        detail = error;
      }
    } else if (body.trim().isNotEmpty) {
      detail = body.trim().length > 200 ? '${body.trim().substring(0, 200)}…' : body.trim();
    }
    EchoLog.error(_logTag, '$action（HTTP $status）');
    return LlmConnectionException(
      '$action（HTTP $status）：${maskKeyLike(detail)}',
      statusCode: status,
    );
  }

  LlmConnectionException _mapDioException(DioException error, String action) {
    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout) {
      return LlmConnectionException('$action：请求超时');
    }
    if (error.type == DioExceptionType.badResponse) {
      return _errorFor(
        error.response?.statusCode ?? 0,
        error.response?.data?.toString() ?? '',
        action,
      );
    }
    final description =
        error.type == DioExceptionType.connectionError || error.type == DioExceptionType.unknown
        ? '无法连接服务器，请检查地址与网络'
        : '网络请求失败（${error.type.name}）';
    return LlmConnectionException('$action：$description');
  }

  /// 宽松 JSON 解析：非 JSON（如 HTML 页面）时给出可操作的 baseUrl 提示。
  dynamic _decodeJson(String body, String action) {
    try {
      return jsonDecode(body);
    } on FormatException {
      final trimmed = body.trimLeft();
      if (trimmed.startsWith('<')) {
        throw LlmConnectionException('$action：端点返回了网页而不是 JSON，baseUrl 可能配置错误（需带 /v1）');
      }
      throw LlmConnectionException('$action：响应内容无法解析');
    }
  }

  static dynamic _tryDecode(String body) {
    try {
      return jsonDecode(body);
    } on FormatException {
      return null;
    }
  }
}
