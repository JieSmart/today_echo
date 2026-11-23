/// buildEndpoint 端点归一测试：尾斜杠安全、/v1 补全与不重复补全。
library;

import 'package:echo_summary/src/llm/endpoint.dart';
import 'package:test/test.dart';

void main() {
  group('buildEndpoint', () {
    test('裸主机补 /v1 再拼 path', () {
      expect(
        buildEndpoint('https://llm.example.com', '/messages').toString(),
        'https://llm.example.com/v1/messages',
      );
    });

    test('baseUrl 已含 /v1 时直接拼 path，不重复补', () {
      expect(
        buildEndpoint('https://llm.example.com/v1', '/messages').toString(),
        'https://llm.example.com/v1/messages',
      );
    });

    test('尾斜杠安全（含 /v1/ 形态）', () {
      expect(
        buildEndpoint('https://llm.example.com/v1/', '/messages').toString(),
        'https://llm.example.com/v1/messages',
      );
      expect(
        buildEndpoint('https://llm.example.com/', '/chat/completions').toString(),
        'https://llm.example.com/v1/chat/completions',
      );
    });

    test('首尾空白被忽略', () {
      expect(
        buildEndpoint('  https://llm.example.com/v1  ', '/models').toString(),
        'https://llm.example.com/v1/models',
      );
    });

    test('带路径前缀的 baseUrl（如聚合网关 /api）也补 /v1', () {
      expect(
        buildEndpoint('https://gw.example.com/api', '/chat/completions').toString(),
        'https://gw.example.com/api/v1/chat/completions',
      );
    });
  });

  group('maskKeyLike', () {
    test('sk- 形态 key 被打码（错误回显 key 的网关）', () {
      expect(
        maskKeyLike('Invalid API key provided: sk-abc123def456ghi789'),
        'Invalid API key provided: sk-***',
      );
    });

    test('多个 key、带下划线/连字符的 key 都盖住', () {
      expect(maskKeyLike('sk-aaaaaaaa_bbbb-cccc and sk-0123456789abcdef'), 'sk-*** and sk-***');
    });

    test('短 sk- 片段（<8 位）与普通文本不动', () {
      expect(maskKeyLike('sk-short ok'), 'sk-short ok');
      expect(maskKeyLike('没有 key 的普通错误'), '没有 key 的普通错误');
    });
  });
}
