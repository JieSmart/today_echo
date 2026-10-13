/// 模型清单与路径计算的单元测试：三档覆盖完整、体积与校验值格式正确、下载地址可回落。
library;

import 'package:echo_core/echo_core.dart';
import 'package:echo_speech/echo_speech.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('kTierFiles', () {
    test('三档都包含 VAD、降噪、分段、声纹与识别模型', () {
      for (final tier in ModelTier.values) {
        final kinds = kTierFiles[tier]!.map((f) => f.kind).toSet();
        expect(
          kinds,
          containsAll([
            SpeechModelKind.vad,
            SpeechModelKind.denoise,
            SpeechModelKind.diarizationSegmentation,
            SpeechModelKind.speakerEmbedding,
            SpeechModelKind.asr,
          ]),
          reason: '$tier',
        );
      }
    });

    test('只有低档带独立标点模型', () {
      for (final tier in ModelTier.values) {
        final hasPunct = kTierFiles[tier]!.any((f) => f.kind == SpeechModelKind.punctuation);
        expect(hasPunct, tier == ModelTier.low, reason: '$tier');
      }
    });

    test('体积为正、sha256 为 64 位小写十六进制、落盘路径不重复', () {
      final hex = RegExp(r'^[0-9a-f]{64}$');
      for (final tier in ModelTier.values) {
        final files = kTierFiles[tier]!;
        expect(files.map((f) => f.path).toSet(), hasLength(files.length));
        for (final f in files) {
          expect(f.bytes, greaterThan(0), reason: f.path);
          expect(hex.hasMatch(f.sha256), isTrue, reason: f.path);
        }
      }
    });

    test('体积从小到大：低 < 中 < 高', () {
      int sum(ModelTier t) => kTierFiles[t]!.fold(0, (s, f) => s + f.bytes);
      expect(sum(ModelTier.low), lessThan(sum(ModelTier.medium)));
      expect(sum(ModelTier.medium), lessThan(sum(ModelTier.high)));
    });
  });

  group('ModelFile.urlFor', () {
    test('有 GitHub 单文件版本时用 GitHub，否则回落到镜像', () {
      for (final f in kTierFiles.values.expand((e) => e)) {
        final gh = f.urlFor(DownloadSource.github);
        if (f.github != null) {
          expect(gh, startsWith('https://github.com/k2-fsa/sherpa-onnx/releases/download/'));
        } else {
          expect(gh, startsWith('https://hf-mirror.com/'));
        }
        expect(f.urlFor(DownloadSource.hfMirror), startsWith('https://hf-mirror.com/'));
      }
    });

    test('探测文件两个来源都有单文件版本', () {
      expect(kProbeFile.github, isNotNull);
    });
  });

  group('SpeechModelPaths', () {
    test('各档识别模型目录不同，共用件路径相同', () {
      const low = SpeechModelPaths('/m', ModelTier.low);
      const mid = SpeechModelPaths('/m', ModelTier.medium);
      const high = SpeechModelPaths('/m', ModelTier.high);
      expect({low.asrDir, mid.asrDir, high.asrDir}, hasLength(3));
      expect(low.vadModel, mid.vadModel);
      expect(mid.denoiserModel, high.denoiserModel);
      expect(low.segmentationModel, '/m/segmentation/pyannote-3.0.onnx');
    });

    test('高档用 ERes2NetV2 声纹，其余用 CAM++', () {
      expect(
        const SpeechModelPaths('/m', ModelTier.high).speakerEmbeddingModel,
        contains('eres2netv2'),
      );
      expect(
        const SpeechModelPaths('/m', ModelTier.medium).speakerEmbeddingModel,
        contains('campplus'),
      );
    });

    test('路径都落在清单声明的文件上', () {
      for (final tier in ModelTier.values) {
        final paths = SpeechModelPaths('/m', tier);
        final declared = kTierFiles[tier]!.map((f) => '/m/${f.path}').toSet();
        for (final path in [
          paths.vadModel,
          paths.denoiserModel,
          paths.segmentationModel,
          paths.speakerEmbeddingModel,
        ]) {
          expect(declared, contains(path), reason: '$tier $path');
        }
        expect(declared.any((d) => d.startsWith('${paths.asrDir}/')), isTrue);
      }
    });
  });
}
