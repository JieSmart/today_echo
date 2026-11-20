/// 模型清单与路径计算的单元测试：四档覆盖完整、体积与校验值格式正确、下载地址可回落
/// （含只在 ModelScope 提供单文件的 max 档 Qwen3-1.7B）。
library;

import 'package:echo_core/echo_core.dart';
import 'package:echo_speech/echo_speech.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('kTierFiles', () {
    test('四档都包含 VAD、降噪、分段、声纹与识别模型', () {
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

    test('声纹模型登记值钉死（2026-11-20 上游实测；曾因登记偏差 1 字节装不上）', () {
      // campplus 与 eres2netv2 的旧登记值各差 1 字节、哈希不匹配，导致下载
      // 校验永远失败、分离拿不到声纹。这里锁死实测值，登记值再漂移时快速
      // 测试层直接失败，不用等带 --tag models 的集成下载兜底。
      final byPath = {
        for (final tier in ModelTier.values)
          for (final f in kTierFiles[tier]!) f.path: f,
      };
      final campplus = byPath['speaker/campplus_zh-cn.onnx']!;
      expect(campplus.bytes, 28281139, reason: 'campplus 上游实测字节数');
      expect(
        campplus.sha256,
        'e6af4d4c444f3dab01d991bb9b7d5af98eb979e329f6c8880a19d5553561ed25',
        reason: 'campplus 上游实测 sha256',
      );
      final eres = byPath['speaker/eres2netv2_zh-cn.onnx']!;
      expect(eres.bytes, 71441527, reason: 'eres2netv2 上游实测字节数');
      expect(
        eres.sha256,
        'eda0bf86422a9725a3523d5a1d3d75dedf340664e0ba65cfc1c7b2a78b6cf0b5',
        reason: 'eres2netv2 上游实测 sha256',
      );
    });

    test('体积从小到大：低 < 中 < 高 < max', () {
      int sum(ModelTier t) => kTierFiles[t]!.fold(0, (s, f) => s + f.bytes);
      expect(sum(ModelTier.low), lessThan(sum(ModelTier.medium)));
      expect(sum(ModelTier.medium), lessThan(sum(ModelTier.high)));
      expect(sum(ModelTier.high), lessThan(sum(ModelTier.max)));
    });

    test('max 档：VAD 与声纹沿用高档文件，分段与降噪、识别为 max 专属', () {
      final maxFiles = kTierFiles[ModelTier.max]!;
      final paths = maxFiles.map((f) => f.path).toSet();
      expect(
        paths,
        containsAll(
          kTierFiles[ModelTier.high]!
              .map((f) => f.path)
              .where((p) => p.contains('silero_vad') || p.contains('eres2netv2')),
        ),
      );
      expect(paths, contains('segmentation/reverb-diarization-v2/model.int8.onnx'));
      expect(paths, contains('denoise/dpdfnet8.onnx'));
      expect(paths.where((p) => p.startsWith('asr/qwen3-asr-1.7b/')), hasLength(6));
      // 高档的 pyannote 分段与 gtcrn 降噪不在 max 清单里。
      expect(paths, isNot(contains('segmentation/pyannote-3.0.onnx')));
      expect(paths, isNot(contains('denoise/gtcrn_simple.onnx')));
    });

    test('max 档 tokenizer 与高档 0.6B 同源（sha256 一致），目录各自独立落盘', () {
      final highTokenizer = kTierFiles[ModelTier.high]!
          .where((f) => f.path.startsWith('asr/qwen3-asr/tokenizer/'))
          .map((f) => f.sha256)
          .toSet();
      final maxTokenizer = kTierFiles[ModelTier.max]!
          .where((f) => f.path.startsWith('asr/qwen3-asr-1.7b/tokenizer/'))
          .map((f) => f.sha256)
          .toSet();
      expect(highTokenizer, maxTokenizer);
      // 目录独立：两档共用件只有 VAD 与声纹，各档安装自洽。
      expect(
        kTierFiles[ModelTier.high]!
            .map((f) => f.path)
            .toSet()
            .intersection(kTierFiles[ModelTier.max]!.map((f) => f.path).toSet()),
        {'vad/silero_vad_v5.onnx', 'speaker/eres2netv2_zh-cn.onnx'},
      );
    });
  });

  group('ModelFile.urlFor', () {
    test('有 GitHub 单文件版本时用 GitHub，否则回落到镜像', () {
      for (final tier in ModelTier.values) {
        for (final f in kTierFiles[tier]!) {
          if (f.modelscope != null && f.hf == null) continue; // 只在 ModelScope 的文件，单独测。
          final gh = f.urlFor(DownloadSource.github);
          if (f.github != null) {
            expect(gh, startsWith('https://github.com/k2-fsa/sherpa-onnx/releases/download/'));
          } else {
            expect(gh, startsWith('https://hf-mirror.com/'));
          }
          expect(f.urlFor(DownloadSource.hfMirror), startsWith('https://hf-mirror.com/'));
        }
      }
    });

    test('只在 ModelScope 提供单文件的文件对任何来源都返回 ModelScope 地址', () {
      for (final f in kTierFiles[ModelTier.max]!.where(
        (f) => f.modelscope != null && f.hf == null,
      )) {
        for (final source in DownloadSource.values) {
          expect(
            f.urlFor(source),
            startsWith('https://www.modelscope.cn/models/'),
            reason: '${f.path} $source',
          );
        }
        expect(f.urlFor(DownloadSource.modelScope), contains('/resolve/master/'));
      }
      // 全清单里只有 max 档 Qwen3-1.7B 的文件是 ModelScope 单一源。
      final msOnly = [
        for (final tier in ModelTier.values)
          for (final f in kTierFiles[tier]!)
            if (f.hf == null) f,
      ];
      expect(msOnly.map((f) => f.path).toSet(), {
        for (final f in kTierFiles[ModelTier.max]!.where((f) => f.path.contains('qwen3-asr-1.7b')))
          f.path,
      });
    });

    test('探测文件两个来源都有单文件版本', () {
      expect(kProbeFile.github, isNotNull);
    });

    test('ModelScope 探测文件走 ModelScope 直链且体积很小', () {
      expect(kModelScopeProbeFile.modelscope, isNotNull);
      expect(
        kModelScopeProbeFile.urlFor(DownloadSource.modelScope),
        startsWith('https://www.modelscope.cn/models/'),
      );
      expect(kModelScopeProbeFile.bytes, lessThan(100000));
    });
  });

  group('kLiveAsrOptions', () {
    test('目录 = 三款可下载流式型号 + 一个免下载的伪流式选项', () {
      expect(kLiveAsrOptions.map((o) => o.id), [
        'zipformer-xlarge',
        'zipformer-large',
        'paraformer',
        kPseudoLiveAsrOptionId,
      ]);
      final pseudo = liveAsrOptionById(kPseudoLiveAsrOptionId)!;
      expect(pseudo.engine, LiveAsrEngine.pseudo);
      expect(pseudo.files, isEmpty, reason: '伪流式无文件清单：复用已装档位的离线识别模型');
      expect(pseudo.downloadBytes, 0);
      // 可下载型号体积为正。
      for (final o in kLiveAsrOptions.take(3)) {
        expect(o.downloadBytes, greaterThan(0), reason: o.id);
      }
    });

    test('伪流式 present 恒真、无独立模型目录', () {
      const paths = SpeechModelPaths('/m', ModelTier.medium);
      expect(paths.liveAsrPresent(kPseudoLiveAsrOptionId), isTrue, reason: '无需下载即就绪');
      expect(
        liveAsrFilesPresent('/nonexistent-root', liveAsrOptionById(kPseudoLiveAsrOptionId)!),
        isTrue,
      );
      expect(
        () => paths.liveAsrDirFor(kPseudoLiveAsrOptionId),
        throwsArgumentError,
        reason: '伪流式复用档位识别模型，没有独立目录',
      );
    });
  });

  group('SpeechModelPaths', () {
    test('各档识别模型目录不同，共用件路径相同', () {
      const low = SpeechModelPaths('/m', ModelTier.low);
      const mid = SpeechModelPaths('/m', ModelTier.medium);
      const high = SpeechModelPaths('/m', ModelTier.high);
      const max = SpeechModelPaths('/m', ModelTier.max);
      expect({low.asrDir, mid.asrDir, high.asrDir, max.asrDir}, hasLength(4));
      expect(low.vadModel, mid.vadModel);
      expect(mid.denoiserModel, high.denoiserModel);
      expect(low.segmentationModel, '/m/segmentation/pyannote-3.0.onnx');
    });

    test('高档与 max 档用 ERes2NetV2 声纹，其余用 CAM++', () {
      expect(
        const SpeechModelPaths('/m', ModelTier.high).speakerEmbeddingModel,
        contains('eres2netv2'),
      );
      expect(
        const SpeechModelPaths('/m', ModelTier.max).speakerEmbeddingModel,
        contains('eres2netv2'),
      );
      expect(
        const SpeechModelPaths('/m', ModelTier.medium).speakerEmbeddingModel,
        contains('campplus'),
      );
    });

    test('max 档：识别目录 1.7B、分段用 reverb v2、降噪用 DPDFNet8', () {
      const paths = SpeechModelPaths('/m', ModelTier.max);
      expect(paths.asrDir, '/m/asr/qwen3-asr-1.7b');
      expect(paths.segmentationModel, '/m/segmentation/reverb-diarization-v2/model.int8.onnx');
      expect(paths.denoiserModel, '/m/denoise/dpdfnet8.onnx');
      expect(paths.denoiserKind, DenoiserModelKind.dpdfnet);
    });

    test('其余档位降噪仍是 GTCRN', () {
      for (final tier in [ModelTier.low, ModelTier.medium, ModelTier.high]) {
        final paths = SpeechModelPaths('/m', tier);
        expect(paths.denoiserKind, DenoiserModelKind.gtcrn, reason: '$tier');
        expect(paths.denoiserModel, '/m/denoise/gtcrn_simple.onnx');
      }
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
