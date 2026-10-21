/// Claude 协议 SSE（`stream: true`）响应解析。
///
/// 为什么流式：网关（openresty 等）对非流式上游响应常有 60 秒级的
/// `proxy_read_timeout`，思考型模型生成全天总结时常超过该时限，整包等待的
/// 连接会被 504 掐断（2026-10-21 真机实录：glm-5.3 总结请求 3 次重试全败，
/// 均在整 60 秒被网关掐断）。流式请求的增量事件持续到达，连接得以保活
/// （同网关同模型实测 177 秒正常完成）。
///
/// 解析在整包收完后统一做：正文量级只有几十 KB，无需增量消费；dio 5 的
/// `receiveTimeout` 语义是「相邻两次收到数据之间的间隔」，流式分片持续
/// 到达时会不断重置，停滞超过该时限才报超时。
///
/// 隐私约束：与总结/判定共用同一条线——只处理文字，不涉及任何文件。
library;

import 'dart:convert';

/// 判断响应体是不是 Claude SSE 事件流（以 `event:` / `data:` 行开头）。
///
/// 端点不支持流式时会退回普通 JSON 响应，此函数返回 false，
/// 调用方继续走非流式解析路径。
bool looksLikeClaudeSse(String body) {
  for (final rawLine in body.split('\n')) {
    final line = rawLine.trim();
    if (line.isEmpty) continue;
    return line.startsWith('event:') || line.startsWith('data:');
  }
  return false;
}

/// SSE 解析结果。
///
/// - [text]：`text_delta` 增量拼接的正文（未 trim）；
/// - [stopReason]：`message_delta` 里的 `stop_reason`（思考型模型把预算全部
///   耗在 thinking 块上时正文为空，用它区分原因）；
/// - [errorType] / [errorMessage]：流中 `error` 事件的内容（如 overloaded），非空即出错。
typedef ClaudeSseResult = ({
  String text,
  String? stopReason,
  String? errorType,
  String? errorMessage,
});

/// 解析 Claude SSE 事件流：拼接 `text_delta` 为正文。
///
/// `thinking_delta`（思考型模型的推理增量）不计入正文；
/// `message_start` / `content_block_start|stop` / `ping` 等事件无需处理。
ClaudeSseResult parseClaudeSseBody(String body) {
  final text = StringBuffer();
  String? stopReason;
  String? errorType;
  String? errorMessage;
  for (final rawLine in body.split('\n')) {
    final line = rawLine.trim();
    if (!line.startsWith('data:')) continue;
    final payload = line.substring(5).trim();
    if (payload.isEmpty || payload == '[DONE]') continue;
    final dynamic decoded = _tryDecode(payload);
    if (decoded is! Map<String, dynamic>) continue;
    switch (decoded['type']) {
      case 'content_block_delta':
        final delta = decoded['delta'];
        if (delta is Map<String, dynamic> && delta['type'] == 'text_delta') {
          text.write((delta['text'] as String?) ?? '');
        }
      case 'message_delta':
        final delta = decoded['delta'];
        if (delta is Map<String, dynamic>) {
          stopReason ??= delta['stop_reason']?.toString();
        }
      case 'error':
        final error = decoded['error'];
        if (error is Map<String, dynamic>) {
          errorType ??= error['type']?.toString();
          errorMessage ??= error['message']?.toString();
        } else if (error != null) {
          errorMessage ??= error.toString();
        }
      default:
        break;
    }
  }
  return (
    text: text.toString(),
    stopReason: stopReason,
    errorType: errorType,
    errorMessage: errorMessage,
  );
}

dynamic _tryDecode(String payload) {
  try {
    return jsonDecode(payload);
  } on FormatException {
    return null;
  }
}
