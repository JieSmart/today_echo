/// OpenAiCompatibleTriageJudge 测试：请求形态、SSE 解析、判定输出解析、
/// 错误映射与 429 重试退避（风格对齐 claude_triage_judge_test.dart）。
library;

import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:echo_core/echo_core.dart';
import 'package:echo_summary/echo_summary.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

class _MockDio extends Mock implements Dio {}

void main() {
  const config = LlmConfig(
    baseUrl: 'https://llm.example.com/v1',
    model: 'glm-4.7',
    apiKey: 'sk-test',
  );

  /// OpenAI 兼容非流式响应（choices[].message.content）。
  Response<String> okResponse(String text) => Response<String>(
    requestOptions: RequestOptions(path: '/v1/chat/completions'),
    statusCode: 200,
    data: jsonEncode({
      'id': 'chatcmpl-1',
      'object': 'chat.completion',
      'choices': [
        {
          'index': 0,
          'message': {'role': 'assistant', 'content': text},
          'finish_reason': 'stop',
        },
      ],
    }),
  );

  /// OpenAI 兼容 SSE 流（choices[].delta.content 增量，[DONE] 收尾）。
  Response<String> sseResponse(String text) => Response<String>(
    requestOptions: RequestOptions(path: '/v1/chat/completions'),
    statusCode: 200,
    data: [
      'data: ${jsonEncode({
        'choices': [
          {
            'delta': {'role': 'assistant'},
          },
        ],
      })}',
      'data: ${jsonEncode({
        'choices': [
          {
            'delta': {'content': text},
          },
        ],
      })}',
      'data: ${jsonEncode({
        'choices': [
          {'delta': <String, dynamic>{}, 'finish_reason': 'stop'},
        ],
      })}',
      'data: [DONE]',
    ].join('\n'),
  );

  void stubPost(_MockDio dio, Future<Response<String>> Function() answer) {
    when(
      () => dio.post<String>(
        any(),
        data: any(named: 'data'),
        options: any(named: 'options'),
      ),
    ).thenAnswer((_) => answer());
  }

  group('输出解析', () {
    test('yes + 标题 → 肯定正事 + 标题', () {
      final judge = OpenAiCompatibleTriageJudge(config: config);
      final d = judge.parse('yes\n晨会对齐 · 华北大区交付排期');
      expect(d.verdict, TriageVerdict.yes);
      expect(d.verdict.status, TriageStatus.confirmed);
      expect(d.title, '晨会对齐 · 华北大区交付排期');
    });

    test('maybe / no → 待确认 / 最近删除', () {
      final judge = OpenAiCompatibleTriageJudge(config: config);
      expect(judge.parse('maybe\n需求讨论').verdict.status, TriageStatus.pending);
      expect(judge.parse('no\n茶水间闲聊').verdict.status, TriageStatus.rejected);
    });

    test('格式不符 → 未定论（按疑似暂存），不抛错', () {
      final judge = OpenAiCompatibleTriageJudge(config: config);
      expect(judge.parse('好的，这段对话是正事').verdict, TriageVerdict.unknown);
      expect(judge.parse('').verdict, TriageVerdict.unknown);
      expect(judge.parse('no').title, isNull);
    });

    test('标题超长视为未给出', () {
      final judge = OpenAiCompatibleTriageJudge(config: config);
      final d = judge.parse('no\n${'长' * 60}');
      expect(d.verdict, TriageVerdict.no);
      expect(d.title, isNull);
    });
  });

  group('请求形状（隐私线：只发文字）', () {
    test('system 在 messages[0]、Bearer 单头、stream:true、路径 /v1/chat/completions', () async {
      final dio = _MockDio();
      Object? capturedData;
      Object? capturedOptions;
      Object? capturedPath;
      stubPost(dio, () {
        return Future.value(okResponse('yes\n晨会'));
      });
      // mocktail 不便在 thenAnswer 里拿调用参数，改用 registered fallback 捕获：
      when(
        () => dio.post<String>(
          any(),
          data: any(named: 'data'),
          options: any(named: 'options'),
        ),
      ).thenAnswer((inv) {
        capturedPath = inv.positionalArguments[0];
        capturedData = inv.namedArguments[const Symbol('data')];
        capturedOptions = inv.namedArguments[const Symbol('options')];
        return Future.value(okResponse('yes\n晨会'));
      });
      final judge = OpenAiCompatibleTriageJudge(config: config, dio: dio, delayFn: (_) async {});
      final d = await judge.judge(
        lines: const ['[09:30:10] 说话人 1：今天过一下排期'],
        glossary: const ['晋中'],
      );
      expect(d.verdict, TriageVerdict.yes);

      final body = capturedData! as Map<String, dynamic>;
      expect(body['model'], 'glm-4.7');
      expect(body['stream'], true, reason: '判定必须流式：网关对非流式响应有 60 秒超时线');
      final messages = body['messages'] as List;
      expect((messages.first as Map)['role'], 'system', reason: 'OpenAI 协议 system 放 messages[0]');
      final user = (messages.last as Map)['content'] as String;
      expect(user, contains('说话人 1：今天过一下排期'));
      expect(user, contains('晋中'));
      expect(body.containsKey('audio'), isFalse);
      final headers = (capturedOptions! as Options).headers!;
      expect(headers['authorization'], 'Bearer sk-test');
      expect(headers.containsKey('x-api-key'), isFalse, reason: 'Bearer 单头，不带 Anthropic 头');
      expect(capturedPath.toString(), contains('/v1/chat/completions'));
    });

    test('baseUrl 不带 /v1 时自动补全为 <base>/v1/chat/completions', () async {
      final dio = _MockDio();
      Object? capturedPath;
      when(
        () => dio.post<String>(
          any(),
          data: any(named: 'data'),
          options: any(named: 'options'),
        ),
      ).thenAnswer((inv) {
        capturedPath = inv.positionalArguments[0];
        return Future.value(okResponse('no\n闲聊'));
      });
      final judge = OpenAiCompatibleTriageJudge(
        config: const LlmConfig(baseUrl: 'https://api.example.com', model: 'glm-4.7', apiKey: 'sk'),
        dio: dio,
        delayFn: (_) async {},
      );
      await judge.judge(lines: const ['x']);
      expect(capturedPath.toString(), 'https://api.example.com/v1/chat/completions');
    });

    test('超长文字稿截断到 6000 字符并标注（成本兜底）', () async {
      final dio = _MockDio();
      Object? capturedData;
      when(
        () => dio.post<String>(
          any(),
          data: any(named: 'data'),
          options: any(named: 'options'),
        ),
      ).thenAnswer((inv) {
        capturedData = inv.namedArguments[const Symbol('data')];
        return Future.value(okResponse('no\n闲聊'));
      });
      final judge = OpenAiCompatibleTriageJudge(config: config, dio: dio, delayFn: (_) async {});
      final longLines = [for (var i = 0; i < 700; i++) '说话人 1：第 $i 句话，凑一点长度'];
      await judge.judge(lines: longLines);

      final messages = (capturedData! as Map)['messages'] as List;
      final user = (messages.last as Map)['content'] as String;
      expect(user, contains('……（超长截断）'));
      expect(user.length, lessThan(6200));
    });

    test('网络超时映射为 SummaryNetworkException 且不自动重试', () async {
      final dio = _MockDio();
      var calls = 0;
      when(
        () => dio.post<String>(
          any(),
          data: any(named: 'data'),
          options: any(named: 'options'),
        ),
      ).thenAnswer((_) async {
        calls++;
        throw DioException(
          requestOptions: RequestOptions(path: '/v1/chat/completions'),
          type: DioExceptionType.connectionTimeout,
        );
      });
      final judge = OpenAiCompatibleTriageJudge(config: config, dio: dio, delayFn: (_) async {});
      await expectLater(judge.judge(lines: const ['x']), throwsA(isA<SummaryNetworkException>()));
      expect(calls, 1);
    });
  });

  group('流式 SSE 响应', () {
    test('delta.content 拼接后照常解析判定结论与标题', () async {
      final dio = _MockDio();
      stubPost(dio, () async => sseResponse('yes\n晨会对齐 · 排期'));
      final judge = OpenAiCompatibleTriageJudge(config: config, dio: dio, delayFn: (_) async {});
      final d = await judge.judge(lines: const ['[09:30:10] 说话人 1：过排期']);
      expect(d.verdict, TriageVerdict.yes);
      expect(d.title, '晨会对齐 · 排期');
    });

    test('流中 error 对象（rate_limit）可重试，恢复后成功', () async {
      final dio = _MockDio();
      var calls = 0;
      when(
        () => dio.post<String>(
          any(),
          data: any(named: 'data'),
          options: any(named: 'options'),
        ),
      ).thenAnswer((_) async {
        calls++;
        return calls == 1
            ? Response<String>(
                requestOptions: RequestOptions(path: '/v1/chat/completions'),
                statusCode: 200,
                data:
                    'data: ${jsonEncode({
                      'error': {'type': 'rate_limit_exceeded', 'message': 'Too many requests'},
                    })}',
              )
            : sseResponse('no\n闲聊');
      });
      final judge = OpenAiCompatibleTriageJudge(config: config, dio: dio, delayFn: (_) async {});
      final d = await judge.judge(lines: const ['x']);
      expect(calls, 2);
      expect(d.verdict, TriageVerdict.no);
    });

    test('流只有空正文 → 可重试，耗尽后抛出（与非流式同口径）', () async {
      final dio = _MockDio();
      var calls = 0;
      when(
        () => dio.post<String>(
          any(),
          data: any(named: 'data'),
          options: any(named: 'options'),
        ),
      ).thenAnswer((_) async {
        calls++;
        return Response<String>(
          requestOptions: RequestOptions(path: '/v1/chat/completions'),
          statusCode: 200,
          data:
              'data: ${jsonEncode({
                'choices': [
                  {
                    'delta': {'role': 'assistant'},
                  },
                ],
              })}\ndata: [DONE]',
        );
      });
      final judge = OpenAiCompatibleTriageJudge(config: config, dio: dio, delayFn: (_) async {});
      await expectLater(
        judge.judge(lines: const ['x']),
        throwsA(
          isA<SummaryException>().having((error) => error.message, 'message', contains('空内容')),
        ),
      );
      expect(calls, 4); // 首次 + 3 次重试
    });

    test('端点退回普通 JSON（不支持流式）时照常解析', () async {
      final dio = _MockDio();
      stubPost(dio, () async => okResponse('maybe\n疑似正事'));
      final judge = OpenAiCompatibleTriageJudge(config: config, dio: dio, delayFn: (_) async {});
      final d = await judge.judge(lines: const ['x']);
      expect(d.verdict, TriageVerdict.maybe);
    });
  });

  group('错误映射与重试', () {
    test('429 指数退避后成功', () async {
      final dio = _MockDio();
      var calls = 0;
      final delays = <Duration>[];
      when(
        () => dio.post<String>(
          any(),
          data: any(named: 'data'),
          options: any(named: 'options'),
        ),
      ).thenAnswer((_) async {
        calls++;
        if (calls < 3) {
          return Response<String>(
            requestOptions: RequestOptions(path: '/v1/chat/completions'),
            statusCode: 429,
            data: 'rate limited',
          );
        }
        return okResponse('no\n闲聊');
      });
      final judge = OpenAiCompatibleTriageJudge(
        config: config,
        dio: dio,
        delayFn: (d) async => delays.add(d),
      );
      final d = await judge.judge(lines: const ['[09:30:10] 说话人 1：中午吃什么']);
      expect(calls, 3);
      expect(d.verdict, TriageVerdict.no);
      // 指数退避：2s → 4s（baseRetryDelay * 2^attempt）。
      expect(delays, [const Duration(seconds: 2), const Duration(seconds: 4)]);
    });

    test('401 不重试，直接抛鉴权异常', () async {
      final dio = _MockDio();
      stubPost(
        dio,
        () async => Response<String>(
          requestOptions: RequestOptions(path: '/v1/chat/completions'),
          statusCode: 401,
          data: 'unauthorized',
        ),
      );
      final judge = OpenAiCompatibleTriageJudge(config: config, dio: dio, delayFn: (_) async {});
      await expectLater(judge.judge(lines: const ['x']), throwsA(isA<SummaryAuthException>()));
    });

    test('200 但 choices 为空 → 视为可重试错误，指数退避后仍空则抛出', () async {
      final dio = _MockDio();
      var calls = 0;
      when(
        () => dio.post<String>(
          any(),
          data: any(named: 'data'),
          options: any(named: 'options'),
        ),
      ).thenAnswer((_) async {
        calls++;
        return Response<String>(
          requestOptions: RequestOptions(path: '/v1/chat/completions'),
          statusCode: 200,
          data: jsonEncode({'id': 'x', 'choices': <Object?>[]}),
        );
      });
      final judge = OpenAiCompatibleTriageJudge(config: config, dio: dio, delayFn: (_) async {});
      await expectLater(
        judge.judge(lines: const ['x']),
        throwsA(
          isA<SummaryException>().having((error) => error.message, 'message', contains('空内容')),
        ),
      );
      expect(calls, 4);
    });

    test('5xx 重试耗尽后抛出服务端错误', () async {
      final dio = _MockDio();
      var calls = 0;
      when(
        () => dio.post<String>(
          any(),
          data: any(named: 'data'),
          options: any(named: 'options'),
        ),
      ).thenAnswer((_) async {
        calls++;
        return Response<String>(
          requestOptions: RequestOptions(path: '/v1/chat/completions'),
          statusCode: 503,
          data: 'service unavailable',
        );
      });
      final judge = OpenAiCompatibleTriageJudge(config: config, dio: dio, delayFn: (_) async {});
      await expectLater(
        judge.judge(lines: const ['x']),
        throwsA(isA<SummaryException>().having((e) => e.message, 'message', contains('503'))),
      );
      expect(calls, 4);
    });

    test('200 但 body 是网页（baseUrl 配错）→ 明确提示 baseUrl 问题', () async {
      final dio = _MockDio();
      stubPost(
        dio,
        () async => Response<String>(
          requestOptions: RequestOptions(path: '/v1/chat/completions'),
          statusCode: 200,
          data: '<html><body>404 Not Found</body></html>',
        ),
      );
      final judge = OpenAiCompatibleTriageJudge(config: config, dio: dio, delayFn: (_) async {});
      await expectLater(
        judge.judge(lines: const ['x']),
        throwsA(
          isA<SummaryResponseFormatException>().having(
            (e) => e.message,
            'message',
            contains('baseUrl'),
          ),
        ),
      );
    });
  });
}
