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
  const config = LlmConfig(baseUrl: 'https://api.example.com/v1', model: 'glm-4.7', apiKey: 'sk-test');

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
      when(() => dio.post<String>(any(), data: any(named: 'data'), options: any(named: 'options')))
          .thenAnswer((inv) {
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
      final user = (body['messages'] as List).first['content'] as String;
      expect(user, contains('说话人 1：今天过一下排期'));
      expect(user, contains('晋中'));
      expect(body.containsKey('audio'), isFalse);
      // baseUrl 已含 /v1 时直接追加 /messages。
      expect(capturedPath.toString(), contains('/v1/messages'));
    });
  });

  group('错误映射与重试', () {
    test('429 指数退避后成功', () async {
      final dio = _MockDio();
      var calls = 0;
      when(() => dio.post<String>(any(), data: any(named: 'data'), options: any(named: 'options')))
          .thenAnswer((_) async {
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
      when(() => dio.post<String>(any(), data: any(named: 'data'), options: any(named: 'options')))
          .thenAnswer((_) async => Response<String>(
                requestOptions: RequestOptions(path: '/v1/messages'),
                statusCode: 401,
                data: 'unauthorized',
              ));
      final judge = ClaudeTriageJudge(config: config, dio: dio, delayFn: (_) async {});
      await expectLater(
        judge.judge(lines: const ['x']),
        throwsA(isA<SummaryAuthException>()),
      );
    });

    test('200 但 content 为空 → 视为可重试错误，指数退避后仍空则抛出', () async {
      final dio = _MockDio();
      var calls = 0;
      when(() => dio.post<String>(any(), data: any(named: 'data'), options: any(named: 'options')))
          .thenAnswer((_) async {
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
  });
}
