/// OpenAI 兼容端点 SSE（`stream: true`）响应解析。
///
/// 与 [claude_sse.dart] 同一模式：整包收完后统一解析（正文量级几十 KB，
/// 无需增量消费）；dio 5 的 `receiveTimeout` 语义是「相邻两次收到数据之间
/// 的间隔」，流式分片持续到达时不断重置，停滞超过该时限才报超时。
///
/// OpenAI 兼容流的事件没有 `event:` 行，只有一串 `data: {JSON}` 行，流末以
/// `data: [DONE]` 收尾；每个 JSON 里 `choices[].delta.content` 是正文增量。
///
/// 隐私约束：与总结/判定共用同一条线——只处理文字，不涉及任何文件。
library;

import 'dart:convert';

/// 判断响应体是不是 OpenAI 兼容 SSE 事件流（含 `data:` 行与 `[DONE]` 特征）。
///
/// 端点不支持流式时会退回普通 JSON 响应，此函数返回 false，
/// 调用方继续走非流式解析路径。
bool looksLikeOpenAiSse(String body) {
  var sawData = false;
  for (final rawLine in body.split('\n')) {
    final line = rawLine.trim();
    if (line.isEmpty) continue;
    if (!line.startsWith('data:')) return false;
    sawData = true;
    if (line.substring(5).trim() == '[DONE]') return true;
  }
  // 有 data: 行但没等到 [DONE]（连接被截断）也按 SSE 处理，走 SSE 解析路径。
  return sawData;
}

/// SSE 解析结果。
///
/// - [text]：`choices[].delta.content` 增量拼接的正文（未 trim）；
/// - [errorType] / [errorMessage]：流中 error 对象的内容（部分网关在流中
///   报错），非空即出错。
typedef OpenAiSseResult = ({String text, String? errorType, String? errorMessage});

/// 解析 OpenAI 兼容 SSE 事件流：拼接 `choices[].delta.content` 为正文。
///
/// `[DONE]` 终止；`role` 增量与不含 content 的 delta（如 reasoning 专用字段）
/// 忽略；`error` 对象按类型与消息提取。
OpenAiSseResult parseOpenAiSseBody(String body) {
  final text = StringBuffer();
  String? errorType;
  String? errorMessage;
  var done = false;
  for (final rawLine in body.split('\n')) {
    if (done) break;
    final line = rawLine.trim();
    if (!line.startsWith('data:')) continue;
    final payload = line.substring(5).trim();
    if (payload.isEmpty) continue;
    if (payload == '[DONE]') {
      done = true;
      continue;
    }
    final dynamic decoded = _tryDecode(payload);
    if (decoded is! Map<String, dynamic>) continue;
    final error = decoded['error'];
    if (error != null) {
      if (error is Map<String, dynamic>) {
        errorType ??= error['type']?.toString() ?? error['code']?.toString();
        errorMessage ??= error['message']?.toString();
      } else if (error is String) {
        errorMessage ??= error;
      }
      continue;
    }
    final choices = decoded['choices'];
    if (choices is! List) continue;
    for (final choice in choices) {
      if (choice is! Map<String, dynamic>) continue;
      final delta = choice['delta'];
      if (delta is Map<String, dynamic>) {
        final content = delta['content'];
        if (content is String) {
          text.write(content);
        }
      } else if (delta == null) {
        // 某些网关在最后一个分片（finish_reason 所在）不带 delta，跳过即可。
      }
    }
  }
  return (text: text.toString(), errorType: errorType, errorMessage: errorMessage);
}

dynamic _tryDecode(String payload) {
  try {
    return jsonDecode(payload);
  } on FormatException {
    return null;
  }
}
