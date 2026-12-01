/// ClaudeSummaryGenerator 测试：请求体、鉴权头、baseUrl 拼接、
/// 重试与错误映射（含 HTML 响应的友好报错）、map-reduce 调用次数。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart' as dio;
import 'package:echo_core/echo_core.dart';
import 'package:echo_summary/src/llm/claude_summary_generator.dart';
import 'package:echo_summary/src/prompt/prompt_builder.dart';
import 'package:echo_summary/src/summary_exceptions.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

/// Claude 协议成功响应：content 里多个 text 块拼接。
http.Response message(String content) => http.Response(
  jsonEncode({
    'id': 'msg_1',
    'type': 'message',
    'role': 'assistant',
    'model': 'glm-4.7',
    'content': [
      {'type': 'text', 'text': content},
    ],
    'stop_reason': 'end_turn',
    'usage': {'input_tokens': 10, 'output_tokens': 5},
  }),
  200,
  headers: {'content-type': 'application/json'},
);

http.Response errorResponse(int statusCode, String message) => http.Response(
  jsonEncode({
    'type': 'error',
    'error': {'type': 'invalid_request_error', 'message': message},
  }),
  statusCode,
  headers: {'content-type': 'application/json'},
);

/// Claude 协议流式成功响应：thinking 增量 + 多段 text 增量。
http.Response sseMessage(List<String> textChunks) => http.Response(
  [
    'event: message_start',
    'data: {"type":"message_start","message":{"role":"assistant"}}',
    '',
    'event: content_block_delta',
    'data: {"type":"content_block_delta","index":0,"delta":{"type":"thinking_delta","thinking":"内部推理"}}',
    for (final chunk in textChunks) ...[
      '',
      'event: content_block_delta',
      'data: ${jsonEncode({
        'type': 'content_block_delta',
        'index': 1,
        'delta': {'type': 'text_delta', 'text': chunk},
      })}',
    ],
    '',
    'event: message_delta',
    'data: {"type":"message_delta","delta":{"stop_reason":"end_turn"}}',
    '',
    'event: message_stop',
    'data: {"type":"message_stop"}',
  ].join('\n'),
  200,
  headers: {'content-type': 'text/event-stream; charset=utf-8'},
);

SummaryInputSegment segment(List<String> lines) =>
    SummaryInputSegment(startedAt: DateTime(2026, 10, 12, 9), lines: lines);

LlmConfig config([String baseUrl = 'https://llm.example.com/v1']) =>
    LlmConfig(baseUrl: baseUrl, model: 'glm-4.7', apiKey: 'test-key');

void main() {
  final day = DateTime(2026, 10, 12);

  ClaudeSummaryGenerator makeGenerator(
    http.Client client, {
    int maxRetries = 3,
    List<Duration>? delays,
    PromptBuilder promptBuilder = const PromptBuilder(),
  }) {
    final recorded = delays ?? <Duration>[];
    return ClaudeSummaryGenerator(
      config: config(),
      maxRetries: maxRetries,
      baseRetryDelay: const Duration(seconds: 1),
      dio: _dioOver(client),
      promptBuilder: promptBuilder,
      delayFn: (duration) async => recorded.add(duration),
    );
  }

  group('请求构造', () {
    test('请求体包含 model、system、user 消息、temperature 与 max_tokens；鉴权头齐全', () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        return message('好的总结');
      });
      final generator = makeGenerator(client);
      final result = await generator.generate(
        day: day,
        segments: [
          segment(['[09:30:15] 说话人 1：早上好']),
        ],
        glossary: ['EchoCore'],
      );

      expect(result, '好的总结');
      expect(requests, hasLength(1));
      final request = requests.single;
      expect(request.url.toString(), 'https://llm.example.com/v1/messages');
      expect(request.headers['x-api-key'], 'test-key');
      expect(request.headers['authorization'], 'Bearer test-key');
      expect(request.headers['anthropic-version'], '2023-06-01');
      expect(request.headers['content-type'], contains('application/json'));

      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['model'], 'glm-4.7');
      expect(body['temperature'], 0.3);
      expect(body['max_tokens'], greaterThan(0));
      expect(body['stream'], true, reason: '总结必须流式：网关对非流式响应有 60 秒超时线');
      expect(body['system'] as String, contains('EchoCore'));
      final messages = (body['messages'] as List).cast<Map<String, dynamic>>();
      expect(messages, hasLength(1));
      expect(messages[0]['role'], 'user');
      expect(messages[0]['content'] as String, contains('2026 年 10 月 12 日'));
      expect(messages[0]['content'] as String, contains('早上好'));
    });

    test('baseUrl 带尾斜杠时也正确拼接', () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        return message('ok');
      });
      final generator = ClaudeSummaryGenerator(
        config: config('https://llm.example.com/v1/'),
        dio: _dioOver(client),
        delayFn: (_) async {},
      );
      await generator.generate(
        day: day,
        segments: [
          segment(['hi']),
        ],
      );
      expect(requests.single.url.toString(), 'https://llm.example.com/v1/messages');
    });

    test('baseUrl 已以 /v1 结尾时不再重复 /v1', () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        return message('ok');
      });
      final generator = makeGenerator(client);
      await generator.generate(
        day: day,
        segments: [
          segment(['hi']),
        ],
      );
      expect(requests.single.url.toString(), 'https://llm.example.com/v1/messages');
    });

    test('content 多个 text 块按序拼接', () async {
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'type': 'message',
            'content': [
              {'type': 'text', 'text': '第一段。'},
              {'type': 'thinking', 'thinking': '内部推理不应出现'},
              {'type': 'text', 'text': '第二段。'},
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      final generator = makeGenerator(client);
      final result = await generator.generate(
        day: day,
        segments: [
          segment(['hi']),
        ],
      );
      expect(result, '第一段。第二段。');
    });
  });

  group('map-reduce', () {
    test('两块时共调用 3 次：两次 map、一次 reduce', () async {
      final requests = <http.Request>[];
      var call = 0;
      final client = MockClient((request) async {
        requests.add(request);
        return message('局部/最终 ${call++}');
      });
      final generator = makeGenerator(
        client,
        promptBuilder: const PromptBuilder(chunkCharBudget: 20),
      );
      final result = await generator.generate(
        day: day,
        segments: [
          segment(['a' * 15]),
          segment(['b' * 15]),
        ],
      );
      expect(requests, hasLength(3));
      final bodies = [
        for (final request in requests) jsonDecode(request.body) as Map<String, dynamic>,
      ];
      String userOf(Map<String, dynamic> body) =>
          ((body['messages'] as List).cast<Map<String, dynamic>>().single['content']) as String;
      expect(userOf(bodies[0]), contains('局部总结'));
      expect(userOf(bodies[1]), contains('局部总结'));
      final reduceContent = userOf(bodies[2]);
      expect(reduceContent, contains('片段 1'));
      expect(reduceContent, contains('局部/最终 0'));
      expect(reduceContent, contains('局部/最终 1'));
      expect(result, '局部/最终 2');
    });

    test('未超长时只调用一次', () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        return message('最终');
      });
      final generator = makeGenerator(client);
      await generator.generate(
        day: day,
        segments: [
          segment(['短']),
        ],
      );
      expect(requests, hasLength(1));
    });
  });

  group('流式 SSE 响应', () {
    test('text_delta 拼接为正文，thinking_delta 不计入', () async {
      final client = MockClient((_) async => sseMessage(['今天谈了三件事。', '其一是排期。']));
      final generator = makeGenerator(client);
      final result = await generator.generate(
        day: day,
        segments: [
          segment(['hi']),
        ],
      );
      expect(result, '今天谈了三件事。其一是排期。');
    });

    test('流中 overloaded 错误事件可重试，恢复后成功', () async {
      final delays = <Duration>[];
      var call = 0;
      final client = MockClient(
        (_) async => call++ == 0
            ? http.Response(
                'event: error\ndata: {"type":"error","error":{"type":"overloaded_error","message":"Overloaded"}}',
                200,
                headers: {'content-type': 'text/event-stream; charset=utf-8'},
              )
            : sseMessage(['恢复后的总结']),
      );
      final generator = makeGenerator(client, delays: delays);
      final result = await generator.generate(
        day: day,
        segments: [
          segment(['hi']),
        ],
      );
      expect(result, '恢复后的总结');
      expect(delays, isNotEmpty);
    });

    test('流式只有 thinking 无正文 → 响应格式异常', () async {
      final client = MockClient(
        (_) async => http.Response(
          [
            'data: {"type":"content_block_delta","index":0,"delta":{"type":"thinking_delta","thinking":"想完了"}}',
            'data: {"type":"message_delta","delta":{"stop_reason":"max_tokens"}}',
            'data: {"type":"message_stop"}',
          ].join('\n'),
          200,
          headers: {'content-type': 'text/event-stream; charset=utf-8'},
        ),
      );
      final generator = makeGenerator(client);
      await expectLater(
        generator.generate(
          day: day,
          segments: [
            segment(['hi']),
          ],
        ),
        throwsA(isA<SummaryResponseFormatException>()),
      );
    });

    test('端点退回普通 JSON（不支持流式）时照常解析', () async {
      final client = MockClient((_) async => message('非流式回退'));
      final generator = makeGenerator(client);
      final result = await generator.generate(
        day: day,
        segments: [
          segment(['hi']),
        ],
      );
      expect(result, '非流式回退');
    });
  });

  group('重试与错误映射', () {
    test('429 两次后成功，退避延迟按指数增长', () async {
      final delays = <Duration>[];
      var call = 0;
      final client = MockClient(
        (_) async => call++ < 2 ? errorResponse(429, '太频繁') : message('成功'),
      );
      final generator = makeGenerator(client, delays: delays);
      final result = await generator.generate(
        day: day,
        segments: [
          segment(['hi']),
        ],
      );

      expect(result, '成功');
      expect(delays, [const Duration(seconds: 1), const Duration(seconds: 2)]);
    });

    test('429 超过重试上限后抛出异常', () async {
      var calls = 0;
      final client = MockClient((_) async {
        calls++;
        return errorResponse(429, '额度限流');
      });
      final generator = makeGenerator(client, maxRetries: 2);

      await expectLater(
        generator.generate(
          day: day,
          segments: [
            segment(['hi']),
          ],
        ),
        throwsA(
          isA<SummaryException>().having((error) => error.message, 'message', contains('限流')),
        ),
      );
      // 首次 + 2 次重试。
      expect(calls, 3);
    });

    test('5xx 会重试，耗尽后抛出服务端错误异常', () async {
      var calls = 0;
      final client = MockClient((_) async {
        calls++;
        return errorResponse(502, '网关错误');
      });
      final generator = makeGenerator(client, maxRetries: 1);

      await expectLater(
        generator.generate(
          day: day,
          segments: [
            segment(['hi']),
          ],
        ),
        throwsA(
          isA<SummaryException>().having((error) => error.message, 'message', contains('服务端错误')),
        ),
      );
      expect(calls, 2);
    });

    test('401 鉴权失败不重试，抛出鉴权异常', () async {
      var calls = 0;
      final client = MockClient((_) async {
        calls++;
        return errorResponse(401, '令牌无效');
      });
      final generator = makeGenerator(client);

      await expectLater(
        generator.generate(
          day: day,
          segments: [
            segment(['hi']),
          ],
        ),
        throwsA(isA<SummaryAuthException>()),
      );
      expect(calls, 1);
    });

    test('402 额度不足不重试', () async {
      var calls = 0;
      final client = MockClient((_) async {
        calls++;
        return errorResponse(402, '余额不足');
      });
      final generator = makeGenerator(client);

      await expectLater(
        generator.generate(
          day: day,
          segments: [
            segment(['hi']),
          ],
        ),
        throwsA(isA<SummaryQuotaException>()),
      );
      expect(calls, 1);
    });

    test('200 但 content 为空 → 响应格式异常', () async {
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode({'type': 'message', 'content': <dynamic>[]}),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      final generator = makeGenerator(client);

      await expectLater(
        generator.generate(
          day: day,
          segments: [
            segment(['hi']),
          ],
        ),
        throwsA(isA<SummaryResponseFormatException>()),
      );
    });

    test('200 但返回 HTML 页面 → 提示 baseUrl 配置错误', () async {
      final client = MockClient.streaming(
        (_, _) async => http.StreamedResponse(
          Stream.value('<!doctype html><html lang="zh"><body>控制台页面</body></html>'.codeUnits),
          200,
          headers: {'content-type': 'text/html'},
        ),
      );
      final generator = makeGenerator(client);

      await expectLater(
        generator.generate(
          day: day,
          segments: [
            segment(['hi']),
          ],
        ),
        throwsA(
          isA<SummaryResponseFormatException>().having(
            (error) => error.message,
            'message',
            contains('baseUrl'),
          ),
        ),
      );
    });

    test('端点拒绝 max_tokens=128000 时降级到 8192 重试一次', () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        final budget = (jsonDecode(request.body) as Map<String, dynamic>)['max_tokens'] as int;
        if (budget > 8192) {
          return errorResponse(400, 'max_tokens is too large: 128000');
        }
        return message('降级后的总结');
      });
      final generator = makeGenerator(client);
      final result = await generator.generate(
        day: day,
        segments: [
          segment(['hi']),
        ],
      );

      expect(result, '降级后的总结');
      expect(requests, hasLength(2));
      final budgets = [
        for (final request in requests)
          (jsonDecode(request.body) as Map<String, dynamic>)['max_tokens'],
      ];
      expect(budgets, [128000, 8192]);
    });

    test('降级后仍被拒绝：原样抛出，不无限降级', () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        return errorResponse(400, 'max_tokens is too large');
      });
      final generator = makeGenerator(client);
      await expectLater(
        generator.generate(
          day: day,
          segments: [
            segment(['hi']),
          ],
        ),
        throwsA(
          isA<SummaryException>().having(
            (error) => error.message,
            'message',
            contains('max_tokens'),
          ),
        ),
      );
      expect(requests, hasLength(2), reason: '只降级一次，不进入重试循环');
    });

    test('非 JSON 非 HTML 的 200 响应 → 普通格式异常', () async {
      final client = MockClient.streaming(
        (_, _) async => http.StreamedResponse(Stream.value('plain text'.codeUnits), 200),
      );
      final generator = makeGenerator(client);

      await expectLater(
        generator.generate(
          day: day,
          segments: [
            segment(['hi']),
          ],
        ),
        throwsA(isA<SummaryResponseFormatException>()),
      );
    });
  });
}

/// 把 http.Client 包装成 dio 实例（自定义 HttpClientAdapter，记录原始请求供断言）。
dio.Dio _dioOver(http.Client client) {
  final dioImpl = dio.Dio(dio.BaseOptions(validateStatus: (_) => true));
  dioImpl.httpClientAdapter = _DioHttpClient(client);
  return dioImpl;
}

/// 把 http.Client 适配成 dio 的 HttpClientAdapter。
final class _DioHttpClient implements dio.HttpClientAdapter {
  _DioHttpClient(this._inner);

  final http.Client _inner;

  @override
  void close({bool force = false}) => _inner.close();

  @override
  Future<dio.ResponseBody> fetch(
    dio.RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final request = http.Request(options.method, options.uri);
    options.headers.forEach(
      (String name, dynamic value) => request.headers[name] = value.toString(),
    );
    if (requestStream != null) {
      final bytes = await requestStream.fold<BytesBuilder>(
        BytesBuilder(),
        (builder, chunk) => builder..add(chunk),
      );
      request.bodyBytes = bytes.takeBytes();
    }
    final response = await _inner.send(request);
    final body = await response.stream.fold<BytesBuilder>(
      BytesBuilder(),
      (builder, chunk) => builder..add(chunk),
    );
    return dio.ResponseBody.fromBytes(
      body.takeBytes(),
      response.statusCode,
      headers: {
        for (final entry in response.headers.entries) entry.key: [entry.value],
      },
    );
  }
}
