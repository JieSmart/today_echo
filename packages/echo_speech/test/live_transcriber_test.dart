/// SherpaLiveTranscriber 的纯逻辑测试：流式 token 清洗（中文去空格、英文按词
/// 空格、繁转简）。原生识别部分在 models_integration_test（tag: models）覆盖。
library;

import 'package:echo_speech/echo_speech.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('cleanLiveTokens', () {
    test('中文 token 之间不留空格', () {
      expect(cleanLiveTokens(['今', '天', '天', '气', '很', '好']), '今天天气很好');
    });

    test('英文 BPE 的 ▁ 是词首标记：词间空格、续片直接续写', () {
      expect(cleanLiveTokens(['▁HELLO', '▁W', 'ORLD']), 'HELLO WORLD');
      expect(cleanLiveTokens(['▁HELLO', 'WO', 'RLD']), 'HELLOWORLD');
    });

    test('中英混说：中文紧贴、英文词间空格', () {
      expect(cleanLiveTokens(['▁咱们', '把', 'PPT', '改', '到', '第', '三', '版']), contains('PPT'));
      expect(cleanLiveTokens(['今', '天', '▁讨论', 'Flutter', '升', '级']), contains('Flutter'));
      expect(cleanLiveTokens(['今', '天', '▁讨论', 'Flutter', '升', '级']), isNot(contains('讨 论')));
    });

    test('繁体统一转简体', () {
      expect(cleanLiveTokens(['實', '際', '上', '▁OK']), '实际上 OK');
    });

    test('空序列与空白 token', () {
      expect(cleanLiveTokens([]), '');
      expect(cleanLiveTokens(['', '▁']), '');
    });
  });
}
