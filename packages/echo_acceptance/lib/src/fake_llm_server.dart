/// 验收测试的本地假大模型：起一个 OpenAI 兼容的 `/chat/completions` HTTP 端点。
///
/// 用 `dart:io` 的 [HttpServer] 监听 127.0.0.1 随机端口；记录每个请求的原始
/// body，返回固定的 Markdown 总结。让验收中的 [OpenAiCompatibleSummaryGenerator]
/// 以真实 HTTP 路径跑通（不注入假 http.Client），用于验证请求内容与隐私约束
/// （只发文字、不含文件路径）。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// 本地 OpenAI 兼容假服务器。
final class FakeLlmServer {
  HttpServer? _server;

  /// 捕获到的请求体（按调用顺序，已 jsonDecode）。
  final List<Map<String, dynamic>> bodies = [];

  /// 假服务器固定返回的 Markdown 正文（不带标题）。
  static const String responseMarkdown =
      '## 一句话概览\n\n今天讨论了 Flutter 版本升级计划并确认了待办。\n\n'
      '## 事件与会议\n\n- 上午：讨论版本升级方案，参会：说话人 1。\n\n'
      '## 待办事项\n\n- 说话人 1 完成升级验证。\n\n## 值得记住的信息\n\n- 无\n';

  /// 启动监听（端口 0 由系统分配）。
  Future<void> start() async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server!.listen(_handle, onError: (Object _) {});
  }

  /// OpenAI 兼容 baseUrl（发给 OpenAiCompatibleSummaryGenerator 的 LlmConfig）。
  String get baseUrl {
    final server = _server;
    if (server == null) {
      throw StateError('FakeLlmServer 未启动，须先 start');
    }
    return 'http://127.0.0.1:${server.port}/v4';
  }

  /// 最近一次请求的 messages 数组（role/content 对）。
  List<Map<String, dynamic>> messagesOfLast() =>
      (bodies.last['messages'] as List).cast<Map<String, dynamic>>();

  Future<void> close() async {
    await _server?.close(force: true);
    _server = null;
  }

  Future<void> _handle(HttpRequest request) async {
    final body = await utf8.decoder.bind(request).join();
    final isCompletion = request.method == 'POST' && request.uri.path.endsWith('/chat/completions');
    if (!isCompletion) {
      request.response.statusCode = 404;
      await request.response.close();
      return;
    }
    bodies.add(jsonDecode(body) as Map<String, dynamic>);
    request.response.headers.contentType = ContentType.json;
    request.response.write(
      jsonEncode({
        'id': 'chatcmpl-acceptance',
        'object': 'chat.completion',
        'created': DateTime.now().millisecondsSinceEpoch ~/ 1000,
        'model': bodies.last['model'],
        'choices': [
          {
            'index': 0,
            'message': {'role': 'assistant', 'content': responseMarkdown},
            'finish_reason': 'stop',
          },
        ],
        'usage': {'prompt_tokens': 1, 'completion_tokens': 1, 'total_tokens': 2},
      }),
    );
    await request.response.close();
  }
}
