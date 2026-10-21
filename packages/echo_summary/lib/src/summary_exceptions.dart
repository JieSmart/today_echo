/// echo_summary 的异常体系：把底层 HTTP / SDK 错误转换成消息清晰的中文异常。
///
/// 大模型侧错误分四类：鉴权失败、额度/限流、网络、响应格式错误；
/// 飞书侧统一用 [FeishuPublishException] 携带失败步骤信息。
library;

/// 总结层异常的公共基类。
class SummaryException implements Exception {
  const SummaryException(this.message, [this.cause]);

  /// 面向用户的中文错误描述。
  final String message;

  /// 原始异常（便于日志排查），可为空。
  final Object? cause;

  @override
  String toString() =>
      cause == null ? 'SummaryException: $message' : 'SummaryException: $message（原因：$cause）';
}

/// 大模型鉴权失败：API key 缺失、无效或无权限。
class SummaryAuthException extends SummaryException {
  const SummaryAuthException(super.message, [super.cause]);
}

/// 大模型额度不足或触发限流（重试耗尽后抛出）。
class SummaryQuotaException extends SummaryException {
  const SummaryQuotaException(super.message, [super.cause]);
}

/// 网络或服务端错误：连接失败、超时、5xx。
class SummaryNetworkException extends SummaryException {
  const SummaryNetworkException(super.message, [super.cause]);
}

/// 大模型响应格式错误：无 choices、内容为空或无法解析。
class SummaryResponseFormatException extends SummaryException {
  const SummaryResponseFormatException(super.message, [super.cause]);
}

/// 值得退避重试的大模型错误（429 / 5xx / 流式 overloaded 等瞬时故障）。
///
/// 总结与判定链路据此决定是否重试；耗尽后原样抛给调用方。
class SummaryRetriableException extends SummaryException {
  const SummaryRetriableException(super.message, [super.cause]);
}

/// 飞书发布失败，[step] 标明是哪一步出错（如「创建云文档」）。
class FeishuPublishException extends SummaryException {
  const FeishuPublishException({required this.step, required String message, Object? cause})
    : super(message, cause);

  /// 失败的流程步骤名称。
  final String step;

  @override
  String toString() =>
      'FeishuPublishException: 飞书发布失败（$step）：$message${cause == null ? '' : '（原因：$cause）'}';
}

/// 飞书 API 返回的业务错误（HTTP 200 但 code != 0）。
class FeishuApiException extends SummaryException {
  const FeishuApiException({required this.code, required String message, Object? cause})
    : super(message, cause);

  /// 飞书错误码。
  final int code;

  @override
  String toString() => 'FeishuApiException: code=$code, $message';
}
