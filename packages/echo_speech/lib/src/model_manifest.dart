/// 模型清单：四档（低 / 中 / 高 / max）各需哪些文件、每个文件的体积、sha256 与
/// 下载地址，以及本地路径计算。
///
/// 全部按「单个文件」下载，不需要解压，因此下载体积就是磁盘占用，也便于断点续传。
/// 每个文件给出可用来源：GitHub Release（官方）、hf-mirror（国内镜像）与
/// ModelScope（魔搭，部分官方导出只在这里提供单文件直链）。部分模型在 GitHub 上
/// 只有 tar.bz2 打包，这些文件只在镜像上提供单文件地址，[ModelFile.urlFor] 会自动
/// 回落到可用的来源。体积与 sha256 为实测（max 档 2026-11，其余 2026-10；
/// campplus / eres2netv2 于 2026-11 更正为实测值——旧登记值与上游不符，
/// 曾导致声纹模型永远过不了校验），上游更新时需同步修改。
library;

import 'dart:io';

import 'package:echo_core/echo_core.dart' show DownloadSource, ModelTier, SpeechModelKind;
import 'package:path/path.dart' as p;

const String _gh = 'https://github.com/k2-fsa/sherpa-onnx/releases/download';
const String _hf = 'https://hf-mirror.com';

/// ModelScope 单文件直链前缀（302 到 CDN，DioModelDownloader 自动跟随重定向）。
const String _ms = 'https://www.modelscope.cn/models';

/// 一个需要下载的文件。
final class ModelFile {
  const ModelFile({
    required this.kind,
    required this.path,
    required this.bytes,
    required this.sha256,
    this.hf,
    this.github,
    this.modelscope,
  }) : assert(hf != null || modelscope != null, '至少要有一个可用的下载源');

  final SpeechModelKind kind;

  /// 相对模型根目录的落盘路径，如 `asr/sense-voice/model.int8.onnx`。
  final String path;
  final int bytes;

  /// 小写十六进制；下载完成后校验。
  final String sha256;

  /// hf-mirror 地址（相对 `https://hf-mirror.com/`）；只在 ModelScope 提供
  /// 单文件的官方导出（如 Qwen3-ASR 1.7B）为 null。
  final String? hf;

  /// GitHub Release 单文件地址（相对 release 下载前缀）；只有打包版本时为 null。
  final String? github;

  /// ModelScope 单文件地址（相对 `https://www.modelscope.cn/models/`）；
  /// 该源没有这个文件时为 null。
  final String? modelscope;

  String get name => p.basename(path);

  /// 指定来源的下载地址；该来源没有单文件版本时回落。
  ///
  /// 回落顺序：GitHub 缺单文件回落 hf-mirror；只在 ModelScope 提供单文件的
  /// 文件对任何来源都返回 ModelScope 地址（它是唯一源，回落即返回它）。
  String urlFor(DownloadSource source) => switch (source) {
    DownloadSource.github when github != null => '$_gh/$github',
    DownloadSource.modelScope when modelscope != null => '$_ms/$modelscope',
    _ => hf != null ? '$_hf/$hf' : '$_ms/$modelscope',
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
  bytes: 28281139,
  sha256: 'e6af4d4c444f3dab01d991bb9b7d5af98eb979e329f6c8880a19d5553561ed25',
  hf:
      'csukuangfj/speaker-embedding-models/resolve/main/'
      '3dspeaker_speech_campplus_sv_zh-cn_16k-common.onnx',
  github: 'speaker-recongition-models/3dspeaker_speech_campplus_sv_zh-cn_16k-common.onnx',
);

const _eres2netv2 = ModelFile(
  kind: SpeechModelKind.speakerEmbedding,
  path: 'speaker/eres2netv2_zh-cn.onnx',
  bytes: 71441527,
  sha256: 'eda0bf86422a9725a3523d5a1d3d75dedf340664e0ba65cfc1c7b2a78b6cf0b5',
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

// ---- max 档新增文件（体积与 sha256 为 2026-11 实测）----

/// DPDFNet8 降噪模型（sherpa-onnx release speech-enhancement-models tag）。
const _dpdfnet8 = ModelFile(
  kind: SpeechModelKind.denoise,
  path: 'denoise/dpdfnet8.onnx',
  bytes: 14623619,
  sha256: '2751c1f5a4e849d23a07c675b4c838158b249b42152f10cc318522dd339134f0',
  hf: 'csukuangfj/speech-enhancement-models/resolve/main/dpdfnet8.onnx',
  github: 'speech-enhancement-models/dpdfnet8.onnx',
);

/// reverb-diarization-v2 说话人分段模型（int8，比 pyannote-3.0 更准）。
const _reverbV2 = ModelFile(
  kind: SpeechModelKind.diarizationSegmentation,
  path: 'segmentation/reverb-diarization-v2/model.int8.onnx',
  bytes: 99133046,
  sha256: '44746aada24e7c80ad7d514cf71013748ebdc868729503b06100633b2a1bde53',
  hf: 'csukuangfj/sherpa-onnx-reverb-diarization-v2/resolve/main/model.int8.onnx',
);

/// Qwen3-ASR 1.7B 官方导出（ModelScope zengshuishui/Qwen3-ASR-onnx 的
/// model_1.7B/ 目录）。hf-mirror 与 GitHub 无该导出的单文件镜像，只有
/// ModelScope 一个源；下载地址全部走 [ModelFile.urlFor] 的 ModelScope 回落。
/// tokenizer 三件套与高档 0.6B 的同源（sha256 一致），但两档目录各自独立
/// 落盘（各档安装自洽），清单分开定义；三件套放在该仓库根目录的 tokenizer/
/// 下（model_1.7B/ 里没有），地址走 [_msQwen317TokenizerRepo]。仓库里另有
/// config.json / chat_template.json，sherpa 加载用不到，不进清单。
const _msQwen317Repo = 'zengshuishui/Qwen3-ASR-onnx/resolve/master/model_1.7B';
const _msQwen317TokenizerRepo = 'zengshuishui/Qwen3-ASR-onnx/resolve/master/tokenizer';
const _qwen317Conv = ModelFile(
  kind: SpeechModelKind.asr,
  path: 'asr/qwen3-asr-1.7b/conv_frontend.onnx',
  bytes: 48080441,
  sha256: 'fa894a4ba53da6a4238f2a6ca0b09362e505d39cecbd646051b033e2e8d7e2fb',
  modelscope: '$_msQwen317Repo/conv_frontend.onnx',
);
const _qwen317Encoder = ModelFile(
  kind: SpeechModelKind.asr,
  path: 'asr/qwen3-asr-1.7b/encoder.int8.onnx',
  bytes: 314222162,
  sha256: '436fbd910a0c8914851e5ac1354e807be9f283d08a5da728adaa609731c41469',
  modelscope: '$_msQwen317Repo/encoder.int8.onnx',
);
const _qwen317Decoder = ModelFile(
  kind: SpeechModelKind.asr,
  path: 'asr/qwen3-asr-1.7b/decoder.int8.onnx',
  bytes: 2037458645,
  sha256: 'c43c853fa6e97d08365cb8a5502b360b595cd43c00dc60e4d8ca7cc18cad460b',
  modelscope: '$_msQwen317Repo/decoder.int8.onnx',
);
const _qwen317Merges = ModelFile(
  kind: SpeechModelKind.asr,
  path: 'asr/qwen3-asr-1.7b/tokenizer/merges.txt',
  bytes: 1671853,
  sha256: '8831e4f1a044471340f7c0a83d7bd71306a5b867e95fd870f74d0c5308a904d5',
  modelscope: '$_msQwen317TokenizerRepo/merges.txt',
);
const _qwen317TokenizerConfig = ModelFile(
  kind: SpeechModelKind.asr,
  path: 'asr/qwen3-asr-1.7b/tokenizer/tokenizer_config.json',
  bytes: 12487,
  sha256: '4942d005604266809309cabc9f4e9cb89ce855d59b14681fdc0e1cc62ea26c4c',
  modelscope: '$_msQwen317TokenizerRepo/tokenizer_config.json',
);
const _qwen317Vocab = ModelFile(
  kind: SpeechModelKind.asr,
  path: 'asr/qwen3-asr-1.7b/tokenizer/vocab.json',
  bytes: 2776833,
  sha256: 'ca10d7e9fb3ed18575dd1e277a2579c16d108e32f27439684afa0e10b1440910',
  modelscope: '$_msQwen317TokenizerRepo/vocab.json',
);
const _qwen317 = [
  _qwen317Conv,
  _qwen317Encoder,
  _qwen317Decoder,
  _qwen317Merges,
  _qwen317TokenizerConfig,
  _qwen317Vocab,
];

/// 实时字幕模型目录：三款可下载型号 + 一个免下载的伪流式选项，用户在模型页
/// 自选一款，不随档位内置（2026-10 起改为独立选择）。可下载型号的文件路径
/// 互不重叠，可在盘上共存。
///
/// - `zipformer-xlarge`：流式中文 zipformer xlarge（multi_zh-hans 大语料，
///   2025-06-30 新一代 checkpoint），当前流式中文最强；771 MB，桌面推荐。
/// - `zipformer-large`：同代 large 版，160 MB，速度最快，随身推荐。
/// - `paraformer`：流式双语 paraformer（中英），237 MB，需要英文时的折衷。
/// - `offline-pseudo`：伪流式（[kPseudoLiveAsrOptionId]），无文件清单、
///   无需下载——复用当前已装档位的离线识别模型（PseudoLiveTranscriber），
///   字幕精度与识别档一致，段末才出字。
///
/// 可下载型号的体积与 sha256 为 2026-10 实测；单文件地址只在镜像提供。
const _zipformerXlRepo =
    'csukuangfj/sherpa-onnx-streaming-zipformer-zh-xlarge-int8-2025-06-30/resolve/main';
const _zipformerLgRepo =
    'csukuangfj/sherpa-onnx-streaming-zipformer-zh-int8-2025-06-30/resolve/main';
const _streamingParaformerRepo =
    'csukuangfj/sherpa-onnx-streaming-paraformer-bilingual-zh-en/resolve/main';

/// 实时字幕的可选型号：id 与文件清单。转写器按 [LiveAsrOptionDef.engine]
/// 选择实现（zipformer 走 transducer、paraformer 走 paraformer 的 sherpa
/// 流式配置，pseudo 走复用档位离线识别模型的 PseudoLiveTranscriber）。
enum LiveAsrEngine { zipformer, paraformer, pseudo }

final class LiveAsrOptionDef {
  const LiveAsrOptionDef({required this.id, required this.engine, required this.files});

  /// 型号标识（配置存储与模型页共用）。
  final String id;

  /// 转写器实现形态（pseudo 无 sherpa 流式配置）。
  final LiveAsrEngine engine;

  /// 该型号的全部文件（kind 均为 liveAsr）；伪流式为空。
  final List<ModelFile> files;

  /// 从零下载需要的总字节数（伪流式恒 0）。
  int get downloadBytes => files.fold(0, (s, f) => s + f.bytes);
}

/// 伪流式实时字幕的目录项 id：复用当前已装档位的离线识别模型，无文件清单、
/// 无需下载（present 恒真、无独立模型目录，见 [SpeechModelPaths.liveAsrPresent]
/// 与 [SpeechModelPaths.liveAsrDirFor] 的特判）。
const String kPseudoLiveAsrOptionId = 'offline-pseudo';

/// 伪流式目录项：文件清单为空，因此「已完整落盘」恒真、下载体积恒 0，
/// 下载 / 删除 / 选用的常规路径对它天然退化为「只写选用标记」。
const LiveAsrOptionDef kPseudoLiveAsrOption = LiveAsrOptionDef(
  id: kPseudoLiveAsrOptionId,
  engine: LiveAsrEngine.pseudo,
  files: [],
);

const kLiveAsrOptions = <LiveAsrOptionDef>[
  LiveAsrOptionDef(
    id: 'zipformer-xlarge',
    engine: LiveAsrEngine.zipformer,
    files: [
      ModelFile(
        kind: SpeechModelKind.liveAsr,
        path: 'asr/streaming-zipformer-xlarge/encoder.int8.onnx',
        bytes: 761133737,
        sha256: 'f2c543a0330e1ed0bd09c82e4ae7d3f1cbee10a15feca638fcc4f88083a36b8a',
        hf: '$_zipformerXlRepo/encoder.int8.onnx',
      ),
      ModelFile(
        kind: SpeechModelKind.liveAsr,
        path: 'asr/streaming-zipformer-xlarge/decoder.onnx',
        bytes: 8533022,
        sha256: '8f9c903da2818f207304a3f30b9eeb30028e30398f333c1e95e12c97704173e6',
        hf: '$_zipformerXlRepo/decoder.onnx',
      ),
      ModelFile(
        kind: SpeechModelKind.liveAsr,
        path: 'asr/streaming-zipformer-xlarge/joiner.int8.onnx',
        bytes: 1545417,
        sha256: 'f76ffce14b6ef80098cfdbce8846896ff68133970abc314eafab632f910df0d7',
        hf: '$_zipformerXlRepo/joiner.int8.onnx',
      ),
      ModelFile(
        kind: SpeechModelKind.liveAsr,
        path: 'asr/streaming-zipformer-xlarge/tokens.txt',
        bytes: 18626,
        sha256: '6722bd1585f46f84456b29c3550a343a3cc375b971645773c02ed8e0b4e2405c',
        hf: '$_zipformerXlRepo/tokens.txt',
      ),
    ],
  ),
  LiveAsrOptionDef(
    id: 'zipformer-large',
    engine: LiveAsrEngine.zipformer,
    files: [
      ModelFile(
        kind: SpeechModelKind.liveAsr,
        path: 'asr/streaming-zipformer-large/encoder.int8.onnx',
        bytes: 161141793,
        sha256: '5ac51e27981bb4dab01bb9be4958453ba50c3b61c063ddda0eab23fd3671aa4f',
        hf: '$_zipformerLgRepo/encoder.int8.onnx',
      ),
      ModelFile(
        kind: SpeechModelKind.liveAsr,
        path: 'asr/streaming-zipformer-large/decoder.onnx',
        bytes: 5165083,
        sha256: '06522ad63cec0fdf6809f4e1db9bb4f7d710c34582e3b35db62ac60eccafac7e',
        hf: '$_zipformerLgRepo/decoder.onnx',
      ),
      ModelFile(
        kind: SpeechModelKind.liveAsr,
        path: 'asr/streaming-zipformer-large/joiner.int8.onnx',
        bytes: 1033416,
        sha256: 'b34584dc6f561089e1d747fedebb3765f2caa72c927ef54d7ca55e5ae40a814b',
        hf: '$_zipformerLgRepo/joiner.int8.onnx',
      ),
      ModelFile(
        kind: SpeechModelKind.liveAsr,
        path: 'asr/streaming-zipformer-large/tokens.txt',
        bytes: 20628,
        sha256: '6193c7ea1c96d0d9a1e9652789b40d13a8a913b434a5451e93158f5a09fd6652',
        hf: '$_zipformerLgRepo/tokens.txt',
      ),
    ],
  ),
  LiveAsrOptionDef(
    id: 'paraformer',
    engine: LiveAsrEngine.paraformer,
    files: [
      ModelFile(
        kind: SpeechModelKind.liveAsr,
        path: 'asr/streaming-paraformer/encoder.int8.onnx',
        bytes: 165462184,
        sha256: '81a70226a8934e6ed92aa1d4fc486b428b5398e2f2619ed4897b7294cab90e9a',
        hf: '$_streamingParaformerRepo/encoder.int8.onnx',
      ),
      ModelFile(
        kind: SpeechModelKind.liveAsr,
        path: 'asr/streaming-paraformer/decoder.int8.onnx',
        bytes: 71664561,
        sha256: 'f3cca9f77bb9d93c8fcbfb63ae617b6b1ee96818df3aa3b151c40658fe38594f',
        hf: '$_streamingParaformerRepo/decoder.int8.onnx',
      ),
      ModelFile(
        kind: SpeechModelKind.liveAsr,
        path: 'asr/streaming-paraformer/tokens.txt',
        bytes: 75756,
        sha256: '59aba8873a2ed1e122c25fee421e25f283b63290efbde85c1f01a853d83cb6e6',
        hf: '$_streamingParaformerRepo/tokens.txt',
      ),
    ],
  ),
  kPseudoLiveAsrOption,
];

/// 按 id 查目录项；未知 id（配置残留 / 版本变化）返回 null。
LiveAsrOptionDef? liveAsrOptionById(String id) =>
    kLiveAsrOptions.where((o) => o.id == id).firstOrNull;

/// 某型号的全部文件是否都在 [root] 下完整落盘（按清单字节数粗判）。
/// 文件清单为空（伪流式 offline-pseudo）时恒 true——无需下载即就绪。
bool liveAsrFilesPresent(String root, LiveAsrOptionDef option) {
  for (final f in option.files) {
    final file = File(p.join(root, f.path));
    if (!file.existsSync() || file.lengthSync() != f.bytes) {
      return false;
    }
  }
  return true;
}

/// 四档各需的文件（实时字幕模型不随档位内置，见 kLiveAsrOptions）。
///
/// max 档：Qwen3-ASR 1.7B 官方导出 + reverb v2 分段 + DPDFNet8 降噪，
/// VAD 与声纹（ERes2NetV2）沿用高档文件；不进自动推荐、仅手工可选。
final Map<ModelTier, List<ModelFile>> kTierFiles = {
  ModelTier.low: [_vadV5, _gtcrn, _pyannote, _campplus, ..._paraformer, ..._punct],
  ModelTier.medium: [_vadV5, _gtcrn, _pyannote, _campplus, ..._senseVoice],
  ModelTier.high: [_vadV5, _gtcrn, _pyannote, _eres2netv2, ..._qwen3],
  ModelTier.max: [_vadV5, _dpdfnet8, _reverbV2, _eres2netv2, ..._qwen317],
};

/// 连通性探测用的文件：两个来源都有单文件版本。
const ModelFile kProbeFile = _campplus;

/// ModelScope 连通性探测用的文件：campplus 在 ModelScope 无镜像，
/// 用 max 档 Qwen3-1.7B 的 tokenizer 小文件代替（约 12 KB）。
const ModelFile kModelScopeProbeFile = _qwen317TokenizerConfig;

/// 降噪模型形态（[SpeechModelPaths.denoiserKind] 按档位判定，降噪器据此选
/// sherpa 配置类：gtcrn → OfflineSpeechDenoiserGtcrnModelConfig，
/// dpdfnet → OfflineSpeechDenoiserDpdfNetModelConfig）。
enum DenoiserModelKind { gtcrn, dpdfnet }

/// 某档在本地磁盘上的模型路径，供 VAD/转写/分离/降噪加载模型用。
final class SpeechModelPaths {
  const SpeechModelPaths(this.root, this.tier);

  /// 模型根目录（如应用支持目录下的 `TodayEcho/models`）。
  final String root;
  final ModelTier tier;

  String _at(String relative) => p.join(root, relative);

  String get vadModel => _at(_vadV5.path);

  /// 降噪模型路径：max 档用 DPDFNet8，其余档位用 GTCRN（形态见 [denoiserKind]）。
  String get denoiserModel => _at(tier == ModelTier.max ? _dpdfnet8.path : _gtcrn.path);

  /// 说话人分段模型路径：max 档用 reverb v2，其余档位用 pyannote-3.0。
  String get segmentationModel => _at(tier == ModelTier.max ? _reverbV2.path : _pyannote.path);

  String get speakerEmbeddingModel =>
      _at(tier == ModelTier.high || tier == ModelTier.max ? _eres2netv2.path : _campplus.path);

  /// 降噪模型形态：max 档 DPDFNet8、其余档位 GTCRN，降噪器据此选 sherpa 配置。
  DenoiserModelKind get denoiserKind =>
      tier == ModelTier.max ? DenoiserModelKind.dpdfnet : DenoiserModelKind.gtcrn;

  /// 语音识别模型所在目录。
  String get asrDir => _at(switch (tier) {
    ModelTier.low => 'asr/paraformer-small',
    ModelTier.medium => 'asr/sense-voice',
    ModelTier.high => 'asr/qwen3-asr',
    ModelTier.max => 'asr/qwen3-asr-1.7b',
  });

  /// 低档的独立标点模型目录。
  String get punctuationDir => _at('punct/ct-transformer');

  /// 本档单路/多路转写依赖的模型文件（tokenizer 是目录，预检只要求存在）。
  List<String> get transcriptionModelFiles => switch (tier) {
    ModelTier.low => [
      vadModel,
      _at('asr/paraformer-small/model.int8.onnx'),
      _at('asr/paraformer-small/tokens.txt'),
      _at('punct/ct-transformer/model.int8.onnx'),
      _at('punct/ct-transformer/tokens.json'),
    ],
    ModelTier.medium => [
      vadModel,
      _at('asr/sense-voice/model.int8.onnx'),
      _at('asr/sense-voice/tokens.txt'),
    ],
    ModelTier.high || ModelTier.max => [vadModel, ...qwen3Artifacts],
  };

  /// Qwen3-ASR 目录内的固定文件；max 档目录不同但形态一致。
  List<String> get qwen3Artifacts => [
    p.join(asrDir, 'conv_frontend.onnx'),
    p.join(asrDir, 'encoder.int8.onnx'),
    p.join(asrDir, 'decoder.int8.onnx'),
    p.join(asrDir, 'tokenizer'),
  ];

  /// 说话人分离依赖的模型文件。
  List<String> get diarizationModelFiles => [segmentationModel, speakerEmbeddingModel];

  /// 实时字幕型号 [optionId] 的模型目录（可下载型号三档共用同一份下载）。
  ///
  /// 伪流式（[kPseudoLiveAsrOptionId]）没有独立模型目录——它复用当前档位的
  /// 离线识别模型，调用方应直接用 [SpeechModelPaths] 本身，这里显式抛错防误用。
  String liveAsrDirFor(String optionId) {
    if (optionId == kPseudoLiveAsrOptionId) {
      throw ArgumentError.value(optionId, 'optionId', '伪流式实时字幕无独立模型目录');
    }
    final option = liveAsrOptionById(optionId);
    if (option == null) {
      throw ArgumentError.value(optionId, 'optionId', '未知实时字幕型号');
    }
    return _at(p.dirname(option.files.first.path));
  }

  /// 实时字幕型号 [optionId] 是否全部文件都在（按清单字节数粗判）。
  /// 伪流式无文件清单，恒为 true（无需下载）。
  bool liveAsrPresent(String optionId) {
    if (optionId == kPseudoLiveAsrOptionId) return true;
    final option = liveAsrOptionById(optionId);
    return option != null && liveAsrFilesPresent(root, option);
  }
}
