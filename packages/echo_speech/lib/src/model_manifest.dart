/// 模型清单（下载 URL、体积、解压后所需文件）与本地路径计算。
///
/// 模型一律不进代码仓库，运行时由 [SherpaModelManager] 下载到
/// `<modelsRoot>/<SpeechModelKind.name>/` 目录。
library;

import 'package:echo_core/echo_core.dart' show SpeechModelKind;
import 'package:path/path.dart' as p;

/// GitHub release 的下载地址前缀。
const String kSherpaReleaseUrlPrefix = 'https://github.com/k2-fsa/sherpa-onnx/releases/download/';

/// SenseVoice 压缩包解压后的顶层目录名。
const String kSenseVoiceDirName = 'sherpa-onnx-sense-voice-zh-en-ja-ko-yue-int8-2024-07-17';

/// pyannote 分段模型压缩包解压后的顶层目录名。
const String kPyannoteDirName = 'sherpa-onnx-pyannote-segmentation-3-0';

/// 单个模型包的下载与落盘描述。
final class SpeechModelSpec {
  const SpeechModelSpec({
    required this.kind,
    required this.url,
    required this.expectedBytes,
    required this.requiredFiles,
    this.archiveRoot,
  });

  final SpeechModelKind kind;

  /// 下载地址（curl -I 已验证存在，体积为响应 content-length）。
  final String url;

  /// 期望的下载字节数，用于下载完成后的完整性校验。
  final int expectedBytes;

  /// 解压/落盘后必须存在的文件，相对 `<modelsRoot>/<kind.name>/`。
  final List<String> requiredFiles;

  /// tar.bz2 归档时只解压以该前缀开头的成员；单文件模型为 null。
  final String? archiveRoot;

  /// 是否为需要解压的归档包。
  bool get isArchive => archiveRoot != null;
}

/// 全部模型的清单。体积与 2026-10 实测一致；上游更新时需同步修改。
final Map<SpeechModelKind, SpeechModelSpec> kSpeechModelSpecs = {
  SpeechModelKind.vad: SpeechModelSpec(
    kind: SpeechModelKind.vad,
    url: '${kSherpaReleaseUrlPrefix}asr-models/silero_vad.onnx',
    expectedBytes: 643854,
    requiredFiles: ['silero_vad.onnx'],
  ),
  SpeechModelKind.asr: SpeechModelSpec(
    kind: SpeechModelKind.asr,
    url:
        '${kSherpaReleaseUrlPrefix}asr-models/'
        '$kSenseVoiceDirName.tar.bz2',
    expectedBytes: 163002883,
    archiveRoot: kSenseVoiceDirName,
    requiredFiles: ['$kSenseVoiceDirName/model.int8.onnx', '$kSenseVoiceDirName/tokens.txt'],
  ),
  SpeechModelKind.diarizationSegmentation: SpeechModelSpec(
    kind: SpeechModelKind.diarizationSegmentation,
    url:
        '${kSherpaReleaseUrlPrefix}speaker-segmentation-models/'
        '$kPyannoteDirName.tar.bz2',
    expectedBytes: 6958444,
    archiveRoot: kPyannoteDirName,
    requiredFiles: ['$kPyannoteDirName/model.onnx'],
  ),
  SpeechModelKind.speakerEmbedding: SpeechModelSpec(
    kind: SpeechModelKind.speakerEmbedding,
    url:
        '${kSherpaReleaseUrlPrefix}speaker-recongition-models/'
        '3dspeaker_speech_campplus_sv_zh-cn_16k-common.onnx',
    expectedBytes: 28281138,
    requiredFiles: ['3dspeaker_speech_campplus_sv_zh-cn_16k-common.onnx'],
  ),
  SpeechModelKind.denoise: SpeechModelSpec(
    kind: SpeechModelKind.denoise,
    url: '${kSherpaReleaseUrlPrefix}speech-enhancement-models/gtcrn_simple.onnx',
    expectedBytes: 535638,
    requiredFiles: ['gtcrn_simple.onnx'],
  ),
};

/// 各模型在本地磁盘上的具体路径，供 VAD/转写/分离/降噪加载模型用。
final class SpeechModelPaths {
  const SpeechModelPaths(this.root);

  /// 模型根目录（如应用支持目录下的 `TodayEcho/models`）。
  final String root;

  /// 某类模型所在目录：`<root>/<kind.name>/`。
  String dirOf(SpeechModelKind kind) => p.join(root, kind.name);

  /// Silero VAD 模型。
  String get vadModel => p.join(dirOf(SpeechModelKind.vad), 'silero_vad.onnx');

  /// SenseVoice int8 模型。
  String get asrModel => p.join(dirOf(SpeechModelKind.asr), kSenseVoiceDirName, 'model.int8.onnx');

  /// SenseVoice 词表。
  String get asrTokens => p.join(dirOf(SpeechModelKind.asr), kSenseVoiceDirName, 'tokens.txt');

  /// pyannote 说话人分段模型。
  String get segmentationModel =>
      p.join(dirOf(SpeechModelKind.diarizationSegmentation), kPyannoteDirName, 'model.onnx');

  /// 说话人声纹（嵌入）模型。
  String get speakerEmbeddingModel => p.join(
    dirOf(SpeechModelKind.speakerEmbedding),
    '3dspeaker_speech_campplus_sv_zh-cn_16k-common.onnx',
  );

  /// GTCRN 降噪模型。
  String get denoiserModel => p.join(dirOf(SpeechModelKind.denoise), 'gtcrn_simple.onnx');
}
