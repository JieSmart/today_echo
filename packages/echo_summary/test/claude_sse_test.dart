/// Claude SSE 解析测试：text_delta 拼接、thinking 忽略、error 事件、
/// 边界形态（[DONE]、坏行、空体）。
library;

import 'package:echo_summary/src/llm/claude_sse.dart';
import 'package:test/test.dart';

void main() {
  group('looksLikeClaudeSse', () {
    test('event:/data: 开头识别为 SSE', () {
      expect(looksLikeClaudeSse('event: message_start\ndata: {}\n'), isTrue);
      expect(looksLikeClaudeSse('data: {"type":"message_stop"}'), isTrue);
    });

    test('普通 JSON 与空体不识别', () {
      expect(looksLikeClaudeSse('{"type":"message","content":[]}'), isFalse);
      expect(looksLikeClaudeSse(''), isFalse);
      expect(looksLikeClaudeSse('\n\n'), isFalse);
    });

    test('前导空行不干扰', () {
      expect(looksLikeClaudeSse('\n\nevent: ping\ndata: {}'), isTrue);
    });
  });

  group('parseClaudeSseBody', () {
    test('text_delta 按序拼接，thinking_delta 不计入', () {
      final body = [
        'event: message_start',
        'data: {"type":"message_start","message":{"role":"assistant"}}',
        '',
        'event: content_block_start',
        'data: {"type":"content_block_start","index":0,"content_block":{"type":"thinking"}}',
        '',
        'event: content_block_delta',
        'data: {"type":"content_block_delta","index":0,"delta":{"type":"thinking_delta","thinking":"内部推理"}}',
        '',
        'event: content_block_delta',
        'data: {"type":"content_block_delta","index":1,"delta":{"type":"text_delta","text":"第一句。"}}',
        '',
        'event: content_block_delta',
        'data: {"type":"content_block_delta","index":1,"delta":{"type":"text_delta","text":"第二句。"}}',
        '',
        'event: message_delta',
        'data: {"type":"message_delta","delta":{"stop_reason":"end_turn"}}',
        '',
        'event: message_stop',
        'data: {"type":"message_stop"}',
      ].join('\n');
      final result = parseClaudeSseBody(body);
      expect(result.text, '第一句。第二句。');
      expect(result.stopReason, 'end_turn');
      expect(result.errorType, isNull);
      expect(result.errorMessage, isNull);
    });

    test('只有 thinking 时正文为空，stop_reason 保留 max_tokens 语义', () {
      final body = [
        'data: {"type":"content_block_delta","index":0,"delta":{"type":"thinking_delta","thinking":"想了很多"}}',
        'data: {"type":"message_delta","delta":{"stop_reason":"max_tokens"}}',
        'data: {"type":"message_stop"}',
      ].join('\n');
      final result = parseClaudeSseBody(body);
      expect(result.text, '');
      expect(result.stopReason, 'max_tokens');
    });

    test('error 事件提取 type 与 message', () {
      final body = [
        'event: error',
        'data: {"type":"error","error":{"type":"overloaded_error","message":"Overloaded"}}',
      ].join('\n');
      final result = parseClaudeSseBody(body);
      expect(result.errorType, 'overloaded_error');
      expect(result.errorMessage, 'Overloaded');
    });

    test('坏 JSON 行与非 data 行被忽略，[DONE] 跳过', () {
      final body = [
        ': 注释行',
        'event: ping',
        'data: not-json',
        'data: {"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"正文"}}',
        'data: [DONE]',
      ].join('\n');
      final result = parseClaudeSseBody(body);
      expect(result.text, '正文');
    });

    test('data 后无空格也能解析', () {
      final result = parseClaudeSseBody(
        'data:{"type":"content_block_delta","delta":{"type":"text_delta","text":"紧贴"}}',
      );
      expect(result.text, '紧贴');
    });
  });
}
