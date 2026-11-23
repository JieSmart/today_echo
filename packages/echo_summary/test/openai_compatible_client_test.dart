/// OpenAiCompatibleGenerator 测试：请求体与鉴权头、SSE/非流式解析、
/// 重试与错误映射、max_tokens 降级、map-reduce 调用次数。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart' as dio;
import 'package:echo_core/echo_core.dart';
import 'package:echo_summary/src/llm/openai_compatible_client.dart';
import 'package:echo_summary/src/prompt/prompt_builder.dart';
import 'package:echo_summary/src/summary_exceptions.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

/// OpenAI 兼容非流式成功响应。
http.Response chatCompletion(String content) => http.Response(
  jsonEncode({
    'id': 'chatcmpl-1',
    'object': 'chat.completion',
    'choices': [
      {
        'index': 0,
        'message': {'role': 'assistant', 'content': content},
        'finish_reason': 'stop',
      },
    ],
  }),
  200,
  headers: {'content-type': 'application/json'},
);

http.Response errorResponse(int statusCode, String message) => http.Response(
  jsonEncode({
    'error': {'type': 'invalid_request_error', 'message': message},
  }),
  statusCode,
  headers: {'content-type': 'application/json'},
);

/// OpenAI 兼容流式成功响应。
http.Response sseCompletion(List<String> textChunks) => http.Response(
  [
    'data: {"choices":[{"delta":{"role":"assistant"}}]}',
    for (final chunk in textChunks) ...[
      '',
      'data: ${jsonEncode({
        'choices': [
          {
            'delta': {'content': chunk},
          },
        ],
      })}',
    ],
    '',
    'data: {"choices":[{"delta":{},"finish_reason":"stop"}]}',
    '',
    'data: [DONE]',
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

  OpenAiCompatibleGenerator makeGenerator(
    http.Client client, {
    int maxRetries = 3,
    List<Duration>? delays,
    PromptBuilder promptBuilder = const PromptBuilder(),
  }) {
    final recorded = delays ?? <Duration>[];
    return OpenAiCompatibleGenerator(
      config: config(),
      maxRetries: maxRetries,
      baseRetryDelay: const Duration(seconds: 1),
      dio: _dioOver(client),
      promptBuilder: promptBuilder,
      delayFn: (duration) async => recorded.add(duration),
    );
  }

  group('请求构造', () {
    test('请求体含 model/system/user/temperature/max_tokens/stream；Bearer 单头', () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        return chatCompletion('好的总结');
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
      final request = requests.single;
      expect(request.url.toString(), 'https://llm.example.com/v1/chat/completions');
      expect(request.headers['authorization'], 'Bearer test-key');
      expect(request.headers.containsKey('x-api-key'), isFalse, reason: 'OpenAI 协议不用 x-api-key');
      expect(request.headers.containsKey('anthropic-version'), isFalse);

      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['model'], 'glm-4.7');
      expect(body['temperature'], 0.3);
      expect(body['stream'], true, reason: '总结必须流式：网关对非流式响应有 60 秒超时线');
      final messages = (body['messages'] as List).cast<Map<String, dynamic>>();
      expect(messages, hasLength(2));
      expect(messages[0]['role'], 'system', reason: 'system 提示词放 messages[0]');
      expect(messages[0]['content'] as String, contains('EchoCore'));
      expect(messages[1]['role'], 'user');
      expect(messages[1]['content'] as String, contains('2026 年 10 月 12 日'));
      expect(messages[1]['content'] as String, contains('早上好'));
    });

    test('baseUrl 裸主机（无 /v1）时补 /v1 拼接', () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        return chatCompletion('ok');
      });
      final generator = OpenAiCompatibleGenerator(
        config: config('https://llm.example.com'),
        dio: _dioOver(client),
        delayFn: (_) async {},
      );
      await generator.generate(
        day: day,
        segments: [
          segment(['hi']),
        ],
      );
      expect(requests.single.url.toString(), 'https://llm.example.com/v1/chat/completions');
    });

    test('baseUrl 带尾斜杠时也正确拼接', () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        return chatCompletion('ok');
      });
      final generator = OpenAiCompatibleGenerator(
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
      expect(requests.single.url.toString(), 'https://llm.example.com/v1/chat/completions');
    });
  });

  group('响应解析', () {
    test('流式 SSE delta 拼接为正文', () async {
      final client = MockClient((_) async => sseCompletion(['今天谈了三件事。', '其一是排期。']));
      final generator = makeGenerator(client);
      final result = await generator.generate(
        day: day,
        segments: [
          segment(['hi']),
        ],
      );
      expect(result, '今天谈了三件事。其一是排期。');
    });

    test('端点退回普通 JSON（不支持流式）时照常解析', () async {
      final client = MockClient((_) async => chatCompletion('非流式回退'));
      final generator = makeGenerator(client);
      final result = await generator.generate(
        day: day,
        segments: [
          segment(['hi']),
        ],
      );
      expect(result, '非流式回退');
    });

    test('流中 error 对象映射为异常', () async {
      final client = MockClient(
        (_) async => http.Response(
          'data: {"error":{"type":"server_error","message":"boom"}}',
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
        throwsA(isA<SummaryException>().having((e) => e.message, 'message', contains('boom'))),
      );
    });

    test('200 但 choices 为空 → 响应格式异常', () async {
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode({'choices': <dynamic>[]}),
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
  });

  group('重试与降级', () {
    test('429 两次后成功，退避延迟按指数增长', () async {
      final delays = <Duration>[];
      var call = 0;
      final client = MockClient(
        (_) async => call++ < 2 ? errorResponse(429, '太频繁') : chatCompletion('成功'),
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
      expect(calls, 3);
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

    test('端点拒绝 max_tokens=128000 时降级到 8192 重试一次', () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        final budget = (jsonDecode(request.body) as Map<String, dynamic>)['max_tokens'] as int;
        if (budget > 8192) {
          return errorResponse(400, 'max_tokens is too large: 128000');
        }
        return chatCompletion('降级后的总结');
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
      expect(budgets[0], 128000);
      expect(budgets[1], 8192);
    });
  });

  group('map-reduce', () {
    test('两块时共调用 3 次：两次 map、一次 reduce', () async {
      final requests = <http.Request>[];
      var call = 0;
      final client = MockClient((request) async {
        requests.add(request);
        return chatCompletion('局部/最终 ${call++}');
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
      expect(result, '局部/最终 2');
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
