/// LLM 供应商域的客户端契约：模型列表拉取与连接测试。
///
/// 实现在后续的客户端层（echo_summary 或 app 装配层），本文件只定义接口与
/// 异常类型，供 UI（供应商编辑页）与装配层依赖。隐私约束同 [contracts/summary.dart]：
/// 任何实现只允许发送文字，绝不读取或上传音频文件。
library;

import '../models/llm_provider.dart';

/// 连接测试失败。
final class LlmConnectionException implements Exception {
  const LlmConnectionException(this.message, {this.statusCode});

  /// 面向人读的失败原因（如「HTTP 401」「无法解析主机」）。
  final String message;

  /// HTTP 状态码；非 HTTP 失败（DNS / 超时 / TLS）为 null。
  final int? statusCode;

  @override
  String toString() => statusCode == null
      ? 'LlmConnectionException: $message'
      : 'LlmConnectionException($statusCode): $message';
}

/// 从供应商端点拉取可用模型列表。
abstract interface class ModelListFetcher {
  /// 请求 `{baseUrl}` 下的模型清单，解析为模型条目列表。
  ///
  /// 失败抛异常（网络 / 鉴权 / 响应不合约定），由调用方决定如何呈现。
  Future<List<LlmModelEntry>> fetchModels({
    required String baseUrl,
    required String apiKey,
    required LlmProtocol protocol,
  });
}

/// 对「供应商 + 模型」做一次连通性测试（如一次最小的补全请求）。
abstract interface class ConnectionTester {
  /// 失败抛 [LlmConnectionException]。
  Future<void> testConnection({
    required String baseUrl,
    required String apiKey,
    required LlmProtocol protocol,
    required String modelId,
  });
}

/// 最小文本补全能力：发 system + user，拿回正文。
///
/// 总结生成器与崩溃 AI 归因共用同一套协议/重试/错误映射。
abstract interface class LlmTextCompleter {
  Future<String> complete({required String system, required String user, int? maxTokens});
}
