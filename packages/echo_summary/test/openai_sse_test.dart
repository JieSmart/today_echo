/// OpenAI 兼容 SSE 解析测试：delta 拼接、[DONE] 终止、error 对象提取、
/// looksLikeOpenAiSse 判别（含非流式 JSON 与截断流的判别）。
library;

import 'package:echo_summary/src/llm/openai_sse.dart';
import 'package:test/test.dart';

void main() {
  group('looksLikeOpenAiSse', () {
    test('data: 行 + [DONE] 特征判为 SSE', () {
      expect(looksLikeOpenAiSse('data: {"choices":[]}\n\ndata: [DONE]\n'), isTrue);
    });

    test('普通 JSON 判为非 SSE', () {
      expect(looksLikeOpenAiSse('{"choices":[{"message":{"content":"hi"}}]}'), isFalse);
    });

    test('HTML 判为非 SSE', () {
      expect(looksLikeOpenAiSse('<!doctype html><html></html>'), isFalse);
    });

    test('有 data: 行但被截断（无 [DONE]）仍判为 SSE', () {
      expect(looksLikeOpenAiSse('data: {"choices":[]}'), isTrue);
    });

    test('空串判为非 SSE', () {
      expect(looksLikeOpenAiSse(''), isFalse);
    });
  });

  group('parseOpenAiSseBody', () {
    test('delta.content 多段拼接为正文，role 增量与空 delta 忽略', () {
      final result = parseOpenAiSseBody(
        [
          'data: {"choices":[{"delta":{"role":"assistant"}}]}',
          '',
          'data: {"choices":[{"delta":{"content":"今天谈了"}}]}',
          '',
          'data: {"choices":[{"delta":{"content":"三件事。"}}]}',
          '',
          'data: {"choices":[{"delta":{},"finish_reason":"stop"}]}',
          '',
          'data: [DONE]',
          '',
        ].join('\n'),
      );
      expect(result.text, '今天谈了三件事。');
      expect(result.errorMessage, isNull);
    });

    test('多个 choices 的增量都计入', () {
      final result = parseOpenAiSseBody(
        [
          'data: {"choices":[{"index":0,"delta":{"content":"A"}},{"index":1,"delta":{"content":"B"}}]}',
          'data: [DONE]',
        ].join('\n'),
      );
      expect(result.text, 'AB');
    });

    test('[DONE] 终止：其后内容不计入', () {
      final result = parseOpenAiSseBody(
        [
          'data: {"choices":[{"delta":{"content":"正文"}}]}',
          'data: [DONE]',
          'data: {"choices":[{"delta":{"content":"不应出现"}}]}',
        ].join('\n'),
      );
      expect(result.text, '正文');
    });

    test('流中 error 对象被提取（type 与 message）', () {
      final result = parseOpenAiSseBody(
        ['data: {"error":{"type":"rate_limit_error","message":"Too many requests"}}'].join('\n'),
      );
      expect(result.errorType, 'rate_limit_error');
      expect(result.errorMessage, 'Too many requests');
    });

    test('error 为字符串时也能提取', () {
      final result = parseOpenAiSseBody('data: {"error":"quota exceeded"}');
      expect(result.errorMessage, 'quota exceeded');
    });

    test('非 JSON 的 data 行忽略不抛', () {
      final result = parseOpenAiSseBody(
        ['data: not-json', 'data: {"choices":[{"delta":{"content":"ok"}}]}'].join('\n'),
      );
      expect(result.text, 'ok');
    });

    test('无任何 data 行返回空结果', () {
      final result = parseOpenAiSseBody('');
      expect(result.text, isEmpty);
      expect(result.errorMessage, isNull);
    });
  });
}
