/// 离线语音处理的契约：降噪、转写、说话人分离、模型管理。实现在 echo_speech（sherpa-onnx）。
library;

import '../models/model_setup.dart';
import '../models/transcript.dart';

/// 离线降噪：读入原始 WAV，生成降噪后的 WAV（GTCRN）。
abstract interface class Denoiser {
  Future<void> denoise({required String inputPath, required String outputPath});
}

/// 离线转写：把一段 WAV 转成带时间戳的句子。
abstract interface class Transcriber {
  Future<List<Utterance>> transcribe(String wavPath);
}

/// 说话人分离：给出每段时间是谁在说话（pyannote 分段 + 声纹聚类）。
abstract interface class Diarizer {
  /// [numSpeakers] 已知人数时传入，未知时按聚类阈值自动判断。
  Future<List<SpeakerTurn>> diarize(String wavPath, {int? numSpeakers});
}

/// 模型管理：环境检查、按质量档下载（自动选源、断点续传）、切换档位与清理旧档。
///
/// 模型不进代码仓库，首次启动时下载到本机。
abstract interface class ModelManager {
  /// 当前已完整安装的档位；一个都没有时为 null。
  Future<ModelTier?> installedTier();

  /// 是否已有可用的档位。
  Future<bool> isReady();

  /// 实时字幕模型（流式识别，三档共用）是否已就绪；未就绪时录制没有实时字幕。
  Future<bool> liveAsrReady();

  /// 各档的下载与占用体积（不联网，来自内置清单）。
  List<ModelTierInfo> tiers();

  /// 环境检查：系统、内存、剩余空间、各下载源连通性，并给出推荐档位。
  Future<EnvironmentReport> checkEnvironment();

  /// 选中 [tier] 将下载的文件清单（不联网）：按磁盘现状标注——已完整落盘
  /// 的文件为 done（下载时会跳过），有 `.part` 的带已收字节，其余 waiting。
  /// 已装档位缺实时字幕模型时，liveAsr 文件会显示为待下载。
  List<FileProgress> manifestFor(ModelTier tier);

  /// 下载 [tier] 所需的全部文件。已存在且校验通过的文件跳过；中断后可续传。
  ///
  /// 流结束即安装完成；完成后若存在其他档位的独有文件，会自动删除。
  /// 调用 [pause] 后流以 [ModelDownloadPaused] 结束（不算错误）。
  Stream<ModelDownloadSnapshot> install(ModelTier tier, {DownloadSource? source});

  /// 暂停正在进行的下载（已下载部分保留，下次 [install] 续传）。
  void pause();

  /// 删除 [tier] 的独有文件（不影响其他档位共用的文件）。
  Future<void> remove(ModelTier tier);
}

/// 下载被用户暂停时，[ModelManager.install] 的流以此异常结束。
final class ModelDownloadPaused implements Exception {
  const ModelDownloadPaused();

  @override
  String toString() => 'ModelDownloadPaused';
}
