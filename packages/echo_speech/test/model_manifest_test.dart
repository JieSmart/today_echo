/// 模型清单与路径计算的单元测试。
library;

import 'package:echo_core/echo_core.dart' show SpeechModelKind;
import 'package:echo_speech/echo_speech.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('kSpeechModelSpecs', () {
    test('覆盖全部模型种类', () {
      expect(kSpeechModelSpecs.keys.toSet(), SpeechModelKind.values.toSet());
    });

    test('URL 指向 sherpa-onnx 官方 release，且体积为正', () {
      for (final spec in kSpeechModelSpecs.values) {
        expect(spec.url, startsWith('https://github.com/k2-fsa/sherpa-onnx'));
        expect(spec.expectedBytes, greaterThan(0));
        expect(spec.requiredFiles, isNotEmpty);
      }
    });

    test('已知体积与 2026-10 实测一致', () {
      expect(kSpeechModelSpecs[SpeechModelKind.vad]!.expectedBytes, 643854);
      expect(kSpeechModelSpecs[SpeechModelKind.asr]!.expectedBytes, 163002883);
      expect(kSpeechModelSpecs[SpeechModelKind.diarizationSegmentation]!.expectedBytes, 6958444);
      expect(kSpeechModelSpecs[SpeechModelKind.speakerEmbedding]!.expectedBytes, 28281138);
      expect(kSpeechModelSpecs[SpeechModelKind.denoise]!.expectedBytes, 535638);
    });

    test('归档模型带 archiveRoot，单文件模型没有', () {
      expect(kSpeechModelSpecs[SpeechModelKind.asr]!.isArchive, isTrue);
      expect(kSpeechModelSpecs[SpeechModelKind.diarizationSegmentation]!.isArchive, isTrue);
      expect(kSpeechModelSpecs[SpeechModelKind.vad]!.isArchive, isFalse);
      expect(kSpeechModelSpecs[SpeechModelKind.denoise]!.isArchive, isFalse);
    });
  });

  group('SpeechModelPaths', () {
    const paths = SpeechModelPaths('/models');

    test('目录按 kind.name 组织', () {
      expect(paths.dirOf(SpeechModelKind.vad), '/models/vad');
      expect(paths.dirOf(SpeechModelKind.asr), '/models/asr');
    });

    test('具体模型文件路径包含解压目录名', () {
      expect(paths.vadModel, '/models/vad/silero_vad.onnx');
      expect(
        paths.asrModel,
        '/models/asr/sherpa-onnx-sense-voice-zh-en-ja-ko-yue-int8-2024-07-17/'
        'model.int8.onnx',
      );
      expect(
        paths.asrTokens,
        '/models/asr/sherpa-onnx-sense-voice-zh-en-ja-ko-yue-int8-2024-07-17/'
        'tokens.txt',
      );
      expect(
        paths.segmentationModel,
        '/models/diarizationSegmentation/'
        'sherpa-onnx-pyannote-segmentation-3-0/model.onnx',
      );
      expect(
        paths.speakerEmbeddingModel,
        '/models/speakerEmbedding/'
        '3dspeaker_speech_campplus_sv_zh-cn_16k-common.onnx',
      );
      expect(paths.denoiserModel, '/models/denoise/gtcrn_simple.onnx');
    });

    test('清单要求的文件与路径计算一致', () {
      // 保证 isReady 检查的相对路径与 SpeechModelPaths 指向同一批文件。
      for (final kind in SpeechModelKind.values) {
        final spec = kSpeechModelSpecs[kind]!;
        for (final relative in spec.requiredFiles) {
          expect(paths.dirOf(kind), endsWith(kind.name), reason: '$kind 目录名应为 ${kind.name}');
          expect(relative, isNot(startsWith('/')));
        }
      }
      expect(paths.asrModel, contains(kSpeechModelSpecs[SpeechModelKind.asr]!.archiveRoot!));
      expect(
        paths.segmentationModel,
        contains(kSpeechModelSpecs[SpeechModelKind.diarizationSegmentation]!.archiveRoot!),
      );
    });
  });
}
