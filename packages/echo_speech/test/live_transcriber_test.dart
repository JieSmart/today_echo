/// SherpaLiveTranscriber 的纯逻辑测试：流式 token 清洗（中文去空格、英文按词
/// 空格、繁转简）。原生识别部分在 models_integration_test（tag: models）覆盖。
library;

import 'package:echo_speech/echo_speech.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('端点规则常量（同传档预设）', () {
    test('三规则必须显式赋值且非 0（sherpa 默认全 0 会「出字但永不切分」）', () {
      expect(kEndpointRule1SilenceSeconds, isNot(0));
      expect(kEndpointRule2SilenceSeconds, isNot(0));
      expect(kEndpointRule3UtteranceSeconds, isNot(0));
    });

    test('同传档：停顿 0.8s 定稿、单句 8s 强制切', () {
      expect(kEndpointRule2SilenceSeconds, 0.8);
      expect(kEndpointRule3UtteranceSeconds, 8.0);
    });

    test('rule1 保持 sherpa 标准无语音容忍 2.4s', () {
      expect(kEndpointRule1SilenceSeconds, 2.4);
    });
  });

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

  group('cleanLiveTokens：paraformer @@ 续片风格', () {
    test('@@ 续片无缝拼成完整英文词', () {
      expect(cleanLiveTokens(['and@@', 'roid']), 'android');
      expect(cleanLiveTokens(['inter@@', 'natio@@', 'nal']), 'international');
    });

    test('完整词之间留空格，词中续片不留', () {
      expect(cleanLiveTokens(['hel@@', 'lo', 'wor@@', 'ld']), 'hello world');
    });

    test('中英混说：中文紧贴，英文词前补空格', () {
      expect(cleanLiveTokens(['今', '天', '讨论', 'Flu@@', 'tter', '升', '级']), '今天讨论 Flutter升级');
      // 模型偶尔在英文前后带空格 token：空白 token 原样保留、不当词边界。
      expect(cleanLiveTokens(['好', '的', ' ', 'OK']), '好的 OK');
    });

    test('流里出现 ▁ 即整流按 BPE 处理，@@ 只被剥离', () {
      expect(cleanLiveTokens(['▁an', 'other@@', 'day']), 'anotherday');
    });

    group('字节回退 token（<0xXX>）', () {
      test('连续字节攒齐后按 UTF-8 解码', () {
        // 「荐」= E8 8D 92
        expect(cleanLiveTokens(['谁能推', '<0xE8>', '<0x8D>', '<0x90>']), '谁能推荐');
      });

      test('字节段夹在正常 token 之间也正确解码', () {
        expect(cleanLiveTokens(['再', '<0xE8>', '<0x81>', '<0x98>', '一', '个']), '再聘一个');
      });

      test('不完整的字节残片直接丢弃（被切句切碎的生僻字）', () {
        expect(cleanLiveTokens(['<0xE8>', '<0x8D>']), '');
        expect(cleanLiveTokens(['推', '<0xE8>', '<0x8D>']), '推');
      });
    });
  });
}
