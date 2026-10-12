/// OpenAiCompatibleSummaryGenerator 测试：请求体、鉴权头、baseUrl 拼接、
/// 重试与错误映射、map-reduce 调用次数。
library;

import 'dart:convert';

import 'package:echo_core/src/contracts/summary.dart';
import 'package:echo_summary/src/llm/openai_compatible_summary_generator.dart';
import 'package:echo_summary/src/prompt/prompt_builder.dart';
import 'package:echo_summary/src/summary_exceptions.dart';
import 'package:http/http.dart' as http;
import 'package:test/test.dart';

/// 记录请求、按脚本返回响应的假 HTTP 客户端。
class FakeLlmHttpClient extends http.BaseClient {
  FakeLlmHttpClient(this._responder);

  final http.Response Function(int callIndex, http.Request request) _responder;

  /// 捕获到的请求（按调用顺序）。
  final List<http.Request> requests = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest baseRequest) async {
    final request = baseRequest as http.Request;
    final index = requests.length;
    requests.add(request);
    final response = _responder(index, request);
    return http.StreamedResponse(
      Stream.value(response.bodyBytes),
      response.statusCode,
      headers: response.headers,
      request: request,
    );
  }
}

http.Response completion(String content) => http.Response(
  jsonEncode({
    'id': 'chatcmpl-1',
    'object': 'chat.completion',
    'created': 1790000000,
    'model': 'glm-4.7',
    'choices': [
      {
        'index': 0,
        'message': {'role': 'assistant', 'content': content},
        'finish_reason': 'stop',
      },
    ],
    'usage': {'prompt_tokens': 10, 'completion_tokens': 5, 'total_tokens': 15},
  }),
  200,
  headers: {'content-type': 'application/json'},
);

http.Response errorResponse(int statusCode, String message, {String? code}) => http.Response(
  jsonEncode({
    'error': {'code': code, 'message': message},
  }),
  statusCode,
  headers: {'content-type': 'application/json'},
);

List<Map<String, dynamic>> messagesOf(Map<String, dynamic> body) =>
    (body['messages'] as List).cast<Map<String, dynamic>>();

String userContentOf(Map<String, dynamic> body) => messagesOf(body).last['content'] as String;

SummaryInputSegment segment(List<String> lines) =>
    SummaryInputSegment(startedAt: DateTime(2026, 10, 12, 9), lines: lines);

LlmConfig config([String baseUrl = 'https://open.bigmodel.cn/api/paas/v4']) =>
    LlmConfig(baseUrl: baseUrl, model: 'glm-4.7', apiKey: 'test-key');

void main() {
  final day = DateTime(2026, 10, 12);

  OpenAiCompatibleSummaryGenerator makeGenerator(
    FakeLlmHttpClient client, {
    int maxRetries = 3,
    List<Duration>? delays,
    PromptBuilder promptBuilder = const PromptBuilder(),
  }) {
    final recorded = delays ?? <Duration>[];
    return OpenAiCompatibleSummaryGenerator(
      config: config(),
      maxRetries: maxRetries,
      baseRetryDelay: const Duration(seconds: 1),
      httpClient: client,
      promptBuilder: promptBuilder,
      delayFn: (duration) async => recorded.add(duration),
    );
  }

  group('请求构造', () {
    test('请求体包含 model、system/user 消息与 temperature 0.3', () async {
      final client = FakeLlmHttpClient((_, _) => completion('好的总结'));
      final generator = makeGenerator(client);
      final result = await generator.generate(
        day: day,
        segments: [
          segment(['[09:30:15] 说话人 1：早上好']),
        ],
        glossary: ['EchoCore'],
      );

      expect(result, '好的总结');
      expect(client.requests, hasLength(1));
      final request = client.requests.single;
      expect(request.url.toString(), 'https://open.bigmodel.cn/api/paas/v4/chat/completions');
      expect(request.headers['Authorization'], 'Bearer test-key');
      expect(request.headers['content-type'], contains('application/json'));

      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['model'], 'glm-4.7');
      expect(body['temperature'], 0.3);
      final messages = messagesOf(body);
      expect(messages, hasLength(2));
      expect(messages[0]['role'], 'system');
      expect(messages[0]['content'] as String, contains('EchoCore'));
      expect(messages[1]['role'], 'user');
      expect(messages[1]['content'] as String, contains('2026 年 10 月 12 日'));
      expect(messages[1]['content'] as String, contains('早上好'));
    });

    test('baseUrl 带尾斜杠时也正确拼接', () async {
      final client = FakeLlmHttpClient((_, _) => completion('ok'));
      final generator = OpenAiCompatibleSummaryGenerator(
        config: config('https://open.bigmodel.cn/api/paas/v4/'),
        httpClient: client,
        delayFn: (_) async {},
      );
      await generator.generate(
        day: day,
        segments: [
          segment(['hi']),
        ],
      );
      expect(
        client.requests.single.url.toString(),
        'https://open.bigmodel.cn/api/paas/v4/chat/completions',
      );
    });
  });

  group('map-reduce', () {
    test('两块时共调用 3 次：两次 map、一次 reduce', () async {
      final client = FakeLlmHttpClient((index, _) => completion('局部/最终 $index'));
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
      expect(client.requests, hasLength(3));
      final bodies = [
        for (final request in client.requests) jsonDecode(request.body) as Map<String, dynamic>,
      ];
      expect(userContentOf(bodies[0]), contains('局部总结'));
      expect(userContentOf(bodies[1]), contains('局部总结'));
      final reduceContent = userContentOf(bodies[2]);
      expect(reduceContent, contains('片段 1'));
      expect(reduceContent, contains('局部/最终 0'));
      expect(reduceContent, contains('局部/最终 1'));
      expect(result, '局部/最终 2');
    });

    test('未超长时只调用一次', () async {
      final client = FakeLlmHttpClient((_, _) => completion('最终'));
      final generator = makeGenerator(client);
      await generator.generate(
        day: day,
        segments: [
          segment(['短']),
        ],
      );
      expect(client.requests, hasLength(1));
    });
  });

  group('重试与错误映射', () {
    test('429 两次后成功，退避延迟按指数增长', () async {
      final delays = <Duration>[];
      final client = FakeLlmHttpClient(
        (index, _) => index < 2 ? errorResponse(429, '太频繁') : completion('成功'),
      );
      final generator = makeGenerator(client, delays: delays);
      final result = await generator.generate(
        day: day,
        segments: [
          segment(['hi']),
        ],
      );

      expect(result, '成功');
      expect(client.requests, hasLength(3));
      expect(delays, [const Duration(seconds: 1), const Duration(seconds: 2)]);
    });

    test('429 超过重试上限后抛出异常', () async {
      final client = FakeLlmHttpClient((_, _) => errorResponse(429, '额度限流'));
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
      expect(client.requests, hasLength(3));
    });

    test('5xx 会重试，耗尽后抛出服务端错误异常', () async {
      final client = FakeLlmHttpClient((_, _) => errorResponse(502, '网关错误'));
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
      expect(client.requests, hasLength(2));
    });

    test('401 鉴权失败不重试，抛出鉴权异常', () async {
      final client = FakeLlmHttpClient((_, _) => errorResponse(401, '令牌无效'));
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
      expect(client.requests, hasLength(1));
    });

    test('402 额度不足不重试', () async {
      final client = FakeLlmHttpClient((_, _) => errorResponse(402, '余额不足'));
      final generator = makeGenerator(client);

      await expectLater(
        generator.generate(
          day: day,
          segments: [
            segment(['hi']),
          ],
        ),
        throwsA(isA<SummaryException>()),
      );
      expect(client.requests, hasLength(1));
    });

    test('200 但内容为空 → 响应格式异常', () async {
      final client = FakeLlmHttpClient(
        (_, _) => http.Response(
          jsonEncode({'object': 'chat.completion', 'model': 'glm-4.7', 'choices': <dynamic>[]}),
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
  });
}
