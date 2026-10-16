/// 模型清单：三档（低 / 中 / 高）各需哪些文件、每个文件的体积、sha256 与下载地址，
/// 以及本地路径计算。
///
/// 全部按「单个文件」下载，不需要解压，因此下载体积就是磁盘占用，也便于断点续传。
/// 每个文件给出两个来源：GitHub Release（官方）与 hf-mirror（国内镜像）。部分模型在
/// GitHub 上只有 tar.bz2 打包，这些文件只在镜像上提供单文件地址，[ModelFile.urlFor]
/// 会自动回落到可用的来源。体积与 sha256 为 2026-10 实测，上游更新时需同步修改。
library;

import 'dart:io';

import 'package:echo_core/echo_core.dart' show DownloadSource, ModelTier, SpeechModelKind;
import 'package:path/path.dart' as p;

const String _gh = 'https://github.com/k2-fsa/sherpa-onnx/releases/download';
const String _hf = 'https://hf-mirror.com';

/// 一个需要下载的文件。
final class ModelFile {
  const ModelFile({
    required this.kind,
    required this.path,
    required this.bytes,
    required this.sha256,
    required this.hf,
    this.github,
  });

  final SpeechModelKind kind;

  /// 相对模型根目录的落盘路径，如 `asr/sense-voice/model.int8.onnx`。
  final String path;
  final int bytes;

  /// 小写十六进制；下载完成后校验。
  final String sha256;

  /// hf-mirror 地址（相对 `https://hf-mirror.com/`）。
  final String hf;

  /// GitHub Release 单文件地址（相对 release 下载前缀）；只有打包版本时为 null。
  final String? github;

  String get name => p.basename(path);

  /// 指定来源的下载地址；该来源没有单文件版本时回落到另一个来源。
  String urlFor(DownloadSource source) => switch (source) {
    DownloadSource.github when github != null => '$_gh/$github',
    _ => '$_hf/$hf',
  };
}

// ---- 各模型文件（同一文件在多个档位间共用时只定义一次）----

const _vadV5 = ModelFile(
  kind: SpeechModelKind.vad,
  path: 'vad/silero_vad_v5.onnx',
  bytes: 2313101,
  sha256: '6b99cbfd39246b6706f98ec13c7c50c6b299181f2474fa05cbc8046acc274396',
  hf: 'csukuangfj/vad/resolve/main/silero_vad_v5.onnx',
  github: 'asr-models/silero_vad_v5.onnx',
);

const _gtcrn = ModelFile(
  kind: SpeechModelKind.denoise,
  path: 'denoise/gtcrn_simple.onnx',
  bytes: 535638,
  sha256: 'e77603ac0c23dac3227dd2d7135b3a585cbee2679048aecfa886657d3ae1b534',
  hf: 'csukuangfj/speech-enhancement-models/resolve/main/gtcrn_simple.onnx',
  github: 'speech-enhancement-models/gtcrn_simple.onnx',
);

const _pyannote = ModelFile(
  kind: SpeechModelKind.diarizationSegmentation,
  path: 'segmentation/pyannote-3.0.onnx',
  bytes: 5992913,
  sha256: '220ad67ca923bef2fa91f2390c786097bf305bceb5e261d4af67b38e938e1079',
  hf: 'csukuangfj/sherpa-onnx-pyannote-segmentation-3-0/resolve/main/model.onnx',
);

const _campplus = ModelFile(
  kind: SpeechModelKind.speakerEmbedding,
  path: 'speaker/campplus_zh-cn.onnx',
  bytes: 28281138,
  sha256: 'f682b514c05d947ee3fa91cd6ec6c5c7543479a128373fa29b1faedccd21fd11',
  hf:
      'csukuangfj/speaker-embedding-models/resolve/main/'
      '3dspeaker_speech_campplus_sv_zh-cn_16k-common.onnx',
  github: 'speaker-recongition-models/3dspeaker_speech_campplus_sv_zh-cn_16k-common.onnx',
);

const _eres2netv2 = ModelFile(
  kind: SpeechModelKind.speakerEmbedding,
  path: 'speaker/eres2netv2_zh-cn.onnx',
  bytes: 71441526,
  sha256: 'bf1a75b9930474cf3389ef415e6e5d38ca96fea4a3a00f7e301d080a58ee2239',
  hf:
      'csukuangfj/speaker-embedding-models/resolve/main/'
      '3dspeaker_speech_eres2netv2_sv_zh-cn_16k-common.onnx',
  github: 'speaker-recongition-models/3dspeaker_speech_eres2netv2_sv_zh-cn_16k-common.onnx',
);

const _senseVoiceRepo =
    'csukuangfj/sherpa-onnx-sense-voice-zh-en-ja-ko-yue-2024-07-17/resolve/main';
const _senseVoice = [
  ModelFile(
    kind: SpeechModelKind.asr,
    path: 'asr/sense-voice/model.int8.onnx',
    bytes: 239233841,
    sha256: 'c71f0ce00bec95b07744e116345e33d8cbbe08cef896382cf907bf4b51a2cd51',
    hf: '$_senseVoiceRepo/model.int8.onnx',
  ),
  ModelFile(
    kind: SpeechModelKind.asr,
    path: 'asr/sense-voice/tokens.txt',
    bytes: 315894,
    sha256: 'f449eb28dc567533d7fa59be34e2abca8784f771850c78a47fb731a31429a1dc',
    hf: '$_senseVoiceRepo/tokens.txt',
  ),
];

const _paraformerRepo = 'csukuangfj/sherpa-onnx-paraformer-zh-small-2024-03-09/resolve/main';
const _paraformer = [
  ModelFile(
    kind: SpeechModelKind.asr,
    path: 'asr/paraformer-small/model.int8.onnx',
    bytes: 81828675,
    sha256: '3ef6c19369b912f7caf3cef8e545c5ccd1a33d9d7ec792a46668dc41c4b229ec',
    hf: '$_paraformerRepo/model.int8.onnx',
  ),
  ModelFile(
    kind: SpeechModelKind.asr,
    path: 'asr/paraformer-small/tokens.txt',
    bytes: 75352,
    sha256: '4b2d964e18b9cf139b473003b6698fb2ed9a2a5ec55b93daa677b28f578897aa',
    hf: '$_paraformerRepo/tokens.txt',
  ),
];

const _punctRepo =
    'ranger810/sherpa-onnx-punct-ct-transformer-zh-en-vocab272727-2024-04-12-int8/resolve/main';
const _punct = [
  ModelFile(
    kind: SpeechModelKind.punctuation,
    path: 'punct/ct-transformer/model.int8.onnx',
    bytes: 75519198,
    sha256: '65a3fb9f5ad7bfb96bf69e0dc4481df97f6ee60513c1d94ce981ba6effd524b1',
    hf: '$_punctRepo/model.int8.onnx',
  ),
  ModelFile(
    kind: SpeechModelKind.punctuation,
    path: 'punct/ct-transformer/tokens.json',
    bytes: 4207480,
    sha256: 'c960ab87bccea4aa15cf49a59f71973c2c330b46668048cd8da253749ec71ee3',
    hf: '$_punctRepo/tokens.json',
  ),
];

const _qwen3Repo = 'csukuangfj2/sherpa-onnx-qwen3-asr-0.6B-int8-2026-03-25/resolve/main';
const _qwen3 = [
  ModelFile(
    kind: SpeechModelKind.asr,
    path: 'asr/qwen3-asr/conv_frontend.onnx',
    bytes: 44148281,
    sha256: 'd22dc4423e0940e49884e903d2ea2f7e5567c14fc1aed97e4e26d6b8f208ef9e',
    hf: '$_qwen3Repo/conv_frontend.onnx',
  ),
  ModelFile(
    kind: SpeechModelKind.asr,
    path: 'asr/qwen3-asr/encoder.int8.onnx',
    bytes: 182491662,
    sha256: '60748d3e6744a57c9c91e1b17424a6c2990567e8adceb0783940c03ed98fa9d9',
    hf: '$_qwen3Repo/encoder.int8.onnx',
  ),
  ModelFile(
    kind: SpeechModelKind.asr,
    path: 'asr/qwen3-asr/decoder.int8.onnx',
    bytes: 755914231,
    sha256: '4f6885be5959ae26af3089d38ee7972c5fafbeeb1cf8d5e76eab6d8b61ca5771',
    hf: '$_qwen3Repo/decoder.int8.onnx',
  ),
  ModelFile(
    kind: SpeechModelKind.asr,
    path: 'asr/qwen3-asr/tokenizer/merges.txt',
    bytes: 1671853,
    sha256: '8831e4f1a044471340f7c0a83d7bd71306a5b867e95fd870f74d0c5308a904d5',
    hf: '$_qwen3Repo/tokenizer/merges.txt',
  ),
  ModelFile(
    kind: SpeechModelKind.asr,
    path: 'asr/qwen3-asr/tokenizer/tokenizer_config.json',
    bytes: 12487,
    sha256: '4942d005604266809309cabc9f4e9cb89ce855d59b14681fdc0e1cc62ea26c4c',
    hf: '$_qwen3Repo/tokenizer/tokenizer_config.json',
  ),
  ModelFile(
    kind: SpeechModelKind.asr,
    path: 'asr/qwen3-asr/tokenizer/vocab.json',
    bytes: 2776833,
    sha256: 'ca10d7e9fb3ed18575dd1e277a2579c16d108e32f27439684afa0e10b1440910',
    hf: '$_qwen3Repo/tokenizer/vocab.json',
  ),
];

/// 实时字幕模型：流式双语 zipformer（中英），录制中逐字识别。
/// 三档共用同一组文件（kind 为 liveAsr，不参与档位完整性判定，见
/// sherpa_model_manager 的 _filesPresent）；GitHub 只有 tar.bz2 打包，
/// 单文件地址只在镜像提供。体积与 sha256 为 2026-10 实测。
const _streamingZipformerRepo =
    'csukuangfj/sherpa-onnx-streaming-zipformer-bilingual-zh-en-2023-02-20/resolve/main';
const kLiveAsrFiles = [
  ModelFile(
    kind: SpeechModelKind.liveAsr,
    path: 'asr/streaming-zipformer/encoder-epoch-99-avg-1.int8.onnx',
    bytes: 181895032,
    sha256: '8fa764187a261844f859d7143ebaa563af5d10adfece4c18a8f414c88cba2a9b',
    hf: '$_streamingZipformerRepo/encoder-epoch-99-avg-1.int8.onnx',
  ),
  ModelFile(
    kind: SpeechModelKind.liveAsr,
    path: 'asr/streaming-zipformer/decoder-epoch-99-avg-1.int8.onnx',
    bytes: 13091040,
    sha256: '1a70c593d71e53f023f5f55b0b4cfff5055abb786ee3992e5f63dc2e273cc4fa',
    hf: '$_streamingZipformerRepo/decoder-epoch-99-avg-1.int8.onnx',
  ),
  ModelFile(
    kind: SpeechModelKind.liveAsr,
    path: 'asr/streaming-zipformer/joiner-epoch-99-avg-1.int8.onnx',
    bytes: 3228404,
    sha256: '1ed689c5ed19dbaa725d9d191bb4822b5f4855a39e1ffd28cbc1f340d25b2ee0',
    hf: '$_streamingZipformerRepo/joiner-epoch-99-avg-1.int8.onnx',
  ),
  ModelFile(
    kind: SpeechModelKind.liveAsr,
    path: 'asr/streaming-zipformer/tokens.txt',
    bytes: 56317,
    sha256: 'a8e0e4ec53810e433789b54a5c0134a7eaa2ffca595a6334d54c00da858841d3',
    hf: '$_streamingZipformerRepo/tokens.txt',
  ),
];

/// 三档各需的文件（实时字幕模型三档共用，随档位一起下载）。
final Map<ModelTier, List<ModelFile>> kTierFiles = {
  ModelTier.low: [
    _vadV5,
    _gtcrn,
    _pyannote,
    _campplus,
    ..._paraformer,
    ..._punct,
    ...kLiveAsrFiles,
  ],
  ModelTier.medium: [_vadV5, _gtcrn, _pyannote, _campplus, ..._senseVoice, ...kLiveAsrFiles],
  ModelTier.high: [_vadV5, _gtcrn, _pyannote, _eres2netv2, ..._qwen3, ...kLiveAsrFiles],
};

/// 连通性探测用的文件：两个来源都有单文件版本。
const ModelFile kProbeFile = _campplus;

/// 某档在本地磁盘上的模型路径，供 VAD/转写/分离/降噪加载模型用。
final class SpeechModelPaths {
  const SpeechModelPaths(this.root, this.tier);

  /// 模型根目录（如应用支持目录下的 `TodayEcho/models`）。
  final String root;
  final ModelTier tier;

  String _at(String relative) => p.join(root, relative);

  String get vadModel => _at(_vadV5.path);
  String get denoiserModel => _at(_gtcrn.path);
  String get segmentationModel => _at(_pyannote.path);

  String get speakerEmbeddingModel =>
      _at(tier == ModelTier.high ? _eres2netv2.path : _campplus.path);

  /// 语音识别模型所在目录。
  String get asrDir => _at(switch (tier) {
    ModelTier.low => 'asr/paraformer-small',
    ModelTier.medium => 'asr/sense-voice',
    ModelTier.high => 'asr/qwen3-asr',
  });

  /// 低档的独立标点模型目录。
  String get punctuationDir => _at('punct/ct-transformer');

  /// 实时字幕模型目录（三档共用）；四个文件齐全时实时字幕可用。
  String get liveAsrDir => _at('asr/streaming-zipformer');

  /// 实时字幕模型是否四个文件都在（按清单的字节数粗判，供引擎装配前检查）。
  bool get liveAsrPresent {
    for (final f in kLiveAsrFiles) {
      final file = File(_at(f.path));
      if (!file.existsSync() || file.lengthSync() != f.bytes) return false;
    }
    return true;
  }
}
