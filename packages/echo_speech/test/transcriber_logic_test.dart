/// 分档转写的纯逻辑测试：繁转简、热词格式、各档后处理与模型配置。
library;

import 'package:echo_core/echo_core.dart';
import 'package:echo_speech/echo_speech.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('toSimplified', () {
    test('常见繁体字转为简体', () {
      expect(toSimplified('開放時間：早上9點至下午5點。'), '开放时间：早上9点至下午5点。');
    });

    test('词组优先于逐字（一目瞭然 → 一目了然）', () {
      expect(toSimplified('一目瞭然'), '一目了然');
    });

    test('简体、英文、数字与标点原样保留', () {
      const s = '今天讨论 Flutter 3.47 的计划，OK？';
      expect(toSimplified(s), s);
    });

    test('空字符串', () => expect(toSimplified(''), ''));
  });

  group('hotwordsFrom', () {
    test('英文逗号连接，去掉空项与术语内的逗号', () {
      expect(
        hotwordsFrom(['Flutter', ' ', 'pull request', 'A,B', '甲，乙']),
        'Flutter,pull request,A B,甲 乙',
      );
    });

    test('空术语表为空串', () => expect(hotwordsFrom(const []), ''));
  });

  group('postProcessText', () {
    test('低档调用标点模型', () {
      expect(postProcessText(' 你好世界 ', ModelTier.low, (t) => '$t。'), '你好世界。');
    });

    test('中档原样', () => expect(postProcessText('開會', ModelTier.medium, null), '開會'));

    test('高档繁转简', () => expect(postProcessText('開會', ModelTier.high, null), '开会'));

    test('空文本不调用标点', () {
      var called = false;
      postProcessText('  ', ModelTier.low, (t) {
        called = true;
        return t;
      });
      expect(called, isFalse);
    });
  });

  group('recognizerModelConfig', () {
    test('各档使用对应的模型字段', () {
      final low = recognizerModelConfig(const SpeechModelPaths('/m', ModelTier.low), const [], 2);
      expect(low.paraformer.model, '/m/asr/paraformer-small/model.int8.onnx');
      expect(low.tokens, '/m/asr/paraformer-small/tokens.txt');

      final mid = recognizerModelConfig(
        const SpeechModelPaths('/m', ModelTier.medium),
        const [],
        2,
      );
      expect(mid.senseVoice.model, '/m/asr/sense-voice/model.int8.onnx');
      expect(mid.senseVoice.useInverseTextNormalization, isTrue);

      final high = recognizerModelConfig(const SpeechModelPaths('/m', ModelTier.high), const [
        'GLM',
      ], 2);
      expect(high.qwen3Asr.decoder, '/m/asr/qwen3-asr/decoder.int8.onnx');
      expect(high.qwen3Asr.tokenizer, '/m/asr/qwen3-asr/tokenizer');
      expect(high.qwen3Asr.hotwords, 'GLM');
      // 输出上限受 maxTotalLen 制约，不能调大；maxNewTokens 拉满到与它匹配。
      expect(high.qwen3Asr.maxNewTokens, 512);
      expect(high.qwen3Asr.maxTotalLen, 512);
      expect(high.numThreads, 4);
    });
  });

  group('TieredTranscriber 文件存在性前置检查', () {
    test('WAV 缺失时给人话错误，而不是 sherpa 静默失败报「实际 0 Hz」', () async {
      final transcriber = TieredTranscriber(
        paths: const SpeechModelPaths('/nonexistent-models', ModelTier.medium),
      );
      await expectLater(
        transcriber.transcribe('/nonexistent/audio.wav'),
        throwsA(isA<StateError>().having((error) => error.message, 'message', contains('音频文件不存在'))),
      );
    });
  });
}
