/// ClaudeTriageJudge 测试：判定输出解析、请求体形状（只含文字）、错误映射与重试。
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

  Response<String> okResponse(String text) => Response<String>(
    requestOptions: RequestOptions(path: '/v1/messages'),
    statusCode: 200,
    data: jsonEncode({
      'type': 'message',
      'content': [
        {'type': 'text', 'text': text},
      ],
    }),
  );

  Response<String> sseResponse(String text) => Response<String>(
    requestOptions: RequestOptions(path: '/v1/messages'),
    statusCode: 200,
    data: [
      'data: {"type":"content_block_delta","index":0,"delta":{"type":"thinking_delta","thinking":"推理"}}',
      'data: ${jsonEncode({
        'type': 'content_block_delta',
        'index': 1,
        'delta': {'type': 'text_delta', 'text': text},
      })}',
      'data: {"type":"message_delta","delta":{"stop_reason":"end_turn"}}',
      'data: {"type":"message_stop"}',
    ].join('\n'),
  );

  group('输出解析', () {
    test('yes + 标题 → 肯定正事 + 标题', () {
      final judge = ClaudeTriageJudge(config: config);
      final d = judge.parse('yes\n晨会对齐 · 华北大区交付排期');
      expect(d.verdict, TriageVerdict.yes);
      expect(d.verdict.status, TriageStatus.confirmed);
      expect(d.title, '晨会对齐 · 华北大区交付排期');
    });

    test('maybe / no → 待确认 / 最近删除', () {
      final judge = ClaudeTriageJudge(config: config);
      expect(judge.parse('maybe\n需求讨论').verdict.status, TriageStatus.pending);
      expect(judge.parse('no\n茶水间闲聊').verdict.status, TriageStatus.rejected);
    });

    test('格式不符 → 未定论（按疑似暂存），不抛错', () {
      final judge = ClaudeTriageJudge(config: config);
      expect(judge.parse('好的，这段对话是正事').verdict, TriageVerdict.unknown);
      expect(judge.parse('').verdict, TriageVerdict.unknown);
      expect(judge.parse('no').title, isNull);
    });

    test('标题超长视为未给出', () {
      final judge = ClaudeTriageJudge(config: config);
      final d = judge.parse('no\n${'长' * 60}');
      expect(d.verdict, TriageVerdict.no);
      expect(d.title, isNull);
    });
  });

  group('请求形状（隐私线：只发文字）', () {
    test('请求体只含文字稿与术语表，不含音频/路径', () async {
      final dio = _MockDio();
      Object? capturedData;
      Object? capturedPath;
      when(
        () => dio.post<String>(
          any(),
          data: any(named: 'data'),
          options: any(named: 'options'),
        ),
      ).thenAnswer((inv) {
        capturedPath = inv.positionalArguments[0];
        capturedData = inv.namedArguments[const Symbol('data')];
        return Future.value(okResponse('yes\n晨会'));
      });
      final judge = ClaudeTriageJudge(config: config, dio: dio, delayFn: (_) async {});
      final d = await judge.judge(
        lines: const ['[09:30:10] 说话人 1：今天过一下排期'],
        glossary: const ['晋中'],
      );
      expect(d.verdict, TriageVerdict.yes);

      final body = capturedData! as Map<String, dynamic>;
      expect(body['model'], 'glm-4.7');
      expect(body['stream'], true, reason: '判定必须流式：网关对非流式响应有 60 秒超时线');
      final user = ((body['messages'] as List).first as Map)['content'] as String;
      expect(user, contains('说话人 1：今天过一下排期'));
      expect(user, contains('晋中'));
      expect(body.containsKey('audio'), isFalse);
      // baseUrl 已含 /v1 时直接追加 /messages。
      expect(capturedPath.toString(), contains('/v1/messages'));
    });

    test('baseUrl 不带 /v1 时自动补全为 <base>/v1/messages', () async {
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
      final judge = ClaudeTriageJudge(
        config: const LlmConfig(baseUrl: 'https://api.example.com', model: 'glm-4.7', apiKey: 'sk'),
        dio: dio,
        delayFn: (_) async {},
      );
      await judge.judge(lines: const ['x']);
      expect(capturedPath.toString(), 'https://api.example.com/v1/messages');
    });

    test('baseUrl 带尾斜杠时先去尾斜杠再拼接', () async {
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
      final judge = ClaudeTriageJudge(
        config: const LlmConfig(
          baseUrl: 'https://api.example.com/v1/',
          model: 'glm-4.7',
          apiKey: 'sk',
        ),
        dio: dio,
        delayFn: (_) async {},
      );
      await judge.judge(lines: const ['x']);
      expect(capturedPath.toString(), 'https://api.example.com/v1/messages');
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
      final judge = ClaudeTriageJudge(config: config, dio: dio, delayFn: (_) async {});
      final longLines = [for (var i = 0; i < 700; i++) '说话人 1：第 $i 句话，凑一点长度'];
      await judge.judge(lines: longLines);

      final messages = (capturedData! as Map)['messages'] as List;
      final user = (messages.first as Map)['content'] as String;
      expect(user, contains('……（超长截断）'));
      // 截断后的正文不超过 6000 字符（加上前后 prompt 说明）。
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
          requestOptions: RequestOptions(path: '/v1/messages'),
          type: DioExceptionType.connectionTimeout,
        );
      });
      final judge = ClaudeTriageJudge(config: config, dio: dio, delayFn: (_) async {});
      await expectLater(judge.judge(lines: const ['x']), throwsA(isA<SummaryNetworkException>()));
      // SummaryNetworkException 不可重试：只调用一次。
      expect(calls, 1);
    });
  });

  group('流式 SSE 响应', () {
    test('text_delta 拼接后照常解析判定结论与标题', () async {
      final dio = _MockDio();
      when(
        () => dio.post<String>(
          any(),
          data: any(named: 'data'),
          options: any(named: 'options'),
        ),
      ).thenAnswer((_) async => sseResponse('yes\n晨会对齐 · 排期'));
      final judge = ClaudeTriageJudge(config: config, dio: dio, delayFn: (_) async {});
      final d = await judge.judge(lines: const ['[09:30:10] 说话人 1：过排期']);
      expect(d.verdict, TriageVerdict.yes);
      expect(d.title, '晨会对齐 · 排期');
    });

    test('流式只有 thinking 无正文 → 可重试，耗尽后抛出（与非流式同口径）', () async {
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
          requestOptions: RequestOptions(path: '/v1/messages'),
          statusCode: 200,
          data: [
            'data: {"type":"content_block_delta","index":0,"delta":{"type":"thinking_delta","thinking":"想完"}}',
            'data: {"type":"message_delta","delta":{"stop_reason":"max_tokens"}}',
            'data: {"type":"message_stop"}',
          ].join('\n'),
        );
      });
      final judge = ClaudeTriageJudge(config: config, dio: dio, delayFn: (_) async {});
      await expectLater(
        judge.judge(lines: const ['x']),
        throwsA(
          isA<SummaryException>().having((error) => error.message, 'message', contains('空内容')),
        ),
      );
      expect(calls, 4); // 首次 + 3 次重试
    });

    test('流中 overloaded 错误事件可重试，恢复后成功', () async {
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
                requestOptions: RequestOptions(path: '/v1/messages'),
                statusCode: 200,
                data: 'event: error\ndata: {"type":"error","error":{"type":"overloaded_error","message":"Overloaded"}}',
              )
            : sseResponse('no\n闲聊');
      });
      final judge = ClaudeTriageJudge(config: config, dio: dio, delayFn: (_) async {});
      final d = await judge.judge(lines: const ['x']);
      expect(calls, 2);
      expect(d.verdict, TriageVerdict.no);
    });

    test('端点退回普通 JSON（不支持流式）时照常解析', () async {
      final dio = _MockDio();
      when(
        () => dio.post<String>(
          any(),
          data: any(named: 'data'),
          options: any(named: 'options'),
        ),
      ).thenAnswer((_) async => okResponse('maybe\n疑似正事'));
      final judge = ClaudeTriageJudge(config: config, dio: dio, delayFn: (_) async {});
      final d = await judge.judge(lines: const ['x']);
      expect(d.verdict, TriageVerdict.maybe);
    });
  });

  group('错误映射与重试', () {
    test('429 指数退避后成功', () async {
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
        if (calls < 3) {
          return Response<String>(
            requestOptions: RequestOptions(path: '/v1/messages'),
            statusCode: 429,
            data: 'rate limited',
          );
        }
        return okResponse('no\n闲聊');
      });
      final judge = ClaudeTriageJudge(config: config, dio: dio, delayFn: (_) async {});
      final d = await judge.judge(lines: const ['[09:30:10] 说话人 1：中午吃什么']);
      expect(calls, 3);
      expect(d.verdict, TriageVerdict.no);
    });

    test('401 不重试，直接抛鉴权异常', () async {
      final dio = _MockDio();
      when(
        () => dio.post<String>(
          any(),
          data: any(named: 'data'),
          options: any(named: 'options'),
        ),
      ).thenAnswer(
        (_) async => Response<String>(
          requestOptions: RequestOptions(path: '/v1/messages'),
          statusCode: 401,
          data: 'unauthorized',
        ),
      );
      final judge = ClaudeTriageJudge(config: config, dio: dio, delayFn: (_) async {});
      await expectLater(judge.judge(lines: const ['x']), throwsA(isA<SummaryAuthException>()));
    });

    test('200 但 content 为空 → 视为可重试错误，指数退避后仍空则抛出', () async {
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
          requestOptions: RequestOptions(path: '/v1/messages'),
          statusCode: 200,
          // 思考型模型把 max_tokens 耗尽在 thinking 块上时的典型形状。
          data: jsonEncode({
            'type': 'message',
            'content': [
              {'type': 'thinking', 'thinking': '……'},
            ],
            'stop_reason': 'max_tokens',
          }),
        );
      });
      final judge = ClaudeTriageJudge(config: config, dio: dio, delayFn: (_) async {});
      await expectLater(
        judge.judge(lines: const ['x']),
        throwsA(
          isA<SummaryException>().having((error) => error.message, 'message', contains('空内容')),
        ),
      );
      // 首次 + 3 次重试，都按可重试处理。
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
          requestOptions: RequestOptions(path: '/v1/messages'),
          statusCode: 503,
          data: 'service unavailable',
        );
      });
      final judge = ClaudeTriageJudge(config: config, dio: dio, delayFn: (_) async {});
      await expectLater(
        judge.judge(lines: const ['x']),
        throwsA(isA<SummaryException>().having((e) => e.message, 'message', contains('503'))),
      );
      expect(calls, 4); // 首次 + 3 次重试
    });

    test('402 额度不足：判定器与生成器不同，映射为普通 SummaryException（锁定现状）', () async {
      final dio = _MockDio();
      when(
        () => dio.post<String>(
          any(),
          data: any(named: 'data'),
          options: any(named: 'options'),
        ),
      ).thenAnswer(
        (_) async => Response<String>(
          requestOptions: RequestOptions(path: '/v1/messages'),
          statusCode: 402,
          data: jsonEncode({
            'error': {'message': 'insufficient balance'},
          }),
        ),
      );
      final judge = ClaudeTriageJudge(config: config, dio: dio, delayFn: (_) async {});
      await expectLater(
        judge.judge(lines: const ['x']),
        throwsA(
          isA<SummaryException>().having(
            (e) => e.message,
            'message',
            contains('insufficient balance'),
          ),
        ),
      );
    });

    test('200 但 body 是网页（baseUrl 配错）→ 明确提示 baseUrl 问题', () async {
      final dio = _MockDio();
      when(
        () => dio.post<String>(
          any(),
          data: any(named: 'data'),
          options: any(named: 'options'),
        ),
      ).thenAnswer(
        (_) async => Response<String>(
          requestOptions: RequestOptions(path: '/v1/messages'),
          statusCode: 200,
          data: '<html><body>404 Not Found</body></html>',
        ),
      );
      final judge = ClaudeTriageJudge(config: config, dio: dio, delayFn: (_) async {});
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

    test('200 但 JSON 是数组而非对象 → 响应格式异常', () async {
      final dio = _MockDio();
      when(
        () => dio.post<String>(
          any(),
          data: any(named: 'data'),
          options: any(named: 'options'),
        ),
      ).thenAnswer(
        (_) async => Response<String>(
          requestOptions: RequestOptions(path: '/v1/messages'),
          statusCode: 200,
          data: jsonEncode(['not', 'an', 'object']),
        ),
      );
      final judge = ClaudeTriageJudge(config: config, dio: dio, delayFn: (_) async {});
      await expectLater(
        judge.judge(lines: const ['x']),
        throwsA(isA<SummaryResponseFormatException>()),
      );
    });

    test('200 但缺少 content 数组 → 响应格式异常', () async {
      final dio = _MockDio();
      when(
        () => dio.post<String>(
          any(),
          data: any(named: 'data'),
          options: any(named: 'options'),
        ),
      ).thenAnswer(
        (_) async => Response<String>(
          requestOptions: RequestOptions(path: '/v1/messages'),
          statusCode: 200,
          data: jsonEncode({'type': 'message'}),
        ),
      );
      final judge = ClaudeTriageJudge(config: config, dio: dio, delayFn: (_) async {});
      await expectLater(
        judge.judge(lines: const ['x']),
        throwsA(isA<SummaryResponseFormatException>()),
      );
    });
  });
}
