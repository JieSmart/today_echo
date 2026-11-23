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
}
