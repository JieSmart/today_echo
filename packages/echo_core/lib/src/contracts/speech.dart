/// 离线语音处理的契约：降噪、转写、说话人分离、模型管理。实现在 echo_speech（sherpa-onnx）。
library;

import '../models/model_setup.dart';
import '../models/transcript.dart';
import 'storage.dart';

/// 离线降噪：读入原始 WAV，生成降噪后的 WAV（GTCRN）。
abstract interface class Denoiser {
  Future<void> denoise({required String inputPath, required String outputPath});
}

/// 离线转写：把一段 WAV 转成带时间戳的句子。
abstract interface class Transcriber {
  Future<List<Utterance>> transcribe(String wavPath);
}

/// 多路离线转写：对同一段录音用不同处理路径各识别一次，合并成一份更完整的
/// 文字稿（工单 jiedev/today_echo#1 第二轮）。
///
/// 离线识别是确定性的，同一路径重跑没有信息增益；多路的价值来自不同的输入
/// 音频（原始 vs 降噪）与不同的切分方式（VAD vs 整段分块），每路各有强弱，
/// 合并取长补短。合并保证不比最优单路差（见 transcript_merge.dart）。
abstract interface class MultiPassTranscriber {
  /// [rawPath] 为空（原始音频已被保留策略清理）时抛错：只剩降噪版不足以
  /// 支撑多路（A/B 两路都要原始音频），不静默降级。
  ///
  /// [denoisedPath] 为空或不存在时只跑原始音频的路，不算失败。
  Future<List<Utterance>> transcribeMultiPass({required String rawPath, String? denoisedPath});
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

  /// 实时字幕模型目录（可选型号与体积，不联网，来自内置清单）。
  List<LiveAsrOptionInfo> liveAsrCatalog();

  /// 当前选用的实时字幕型号 id；未选择时 null（录制没有实时字幕）。
  Future<String?> liveAsrSelected();

  /// 某个实时字幕型号是否已完整下载。
  Future<bool> liveAsrInstalled(String optionId);

  /// 选中的实时字幕型号是否已就绪；未就绪时录制没有实时字幕。
  Future<bool> liveAsrReady();

  /// 选用的实时字幕型号将下载的文件清单（不联网，按磁盘现状标注）。
  List<FileProgress> manifestForLiveAsr(String optionId);

  /// 下载实时字幕型号 [optionId]，完成后自动设为选用。
  ///
  /// 快照的 [ModelDownloadSnapshot.tier] 无意义（填当前安装档位或缺省档），
  /// 进度展示用 files/fraction/bytesPerSecond。
  Stream<ModelDownloadSnapshot> installLiveAsr(String optionId, {DownloadSource? source});

  /// 删除已下载的实时字幕型号；若它是当前选用，一并清除选用标记。
  Future<void> removeLiveAsr(String optionId);

  /// 记录用户手动选择/下载/删除过实时字幕型号：此后自动补默认不再生效
  /// （用户可以主动选择「不要实时字幕」）。
  Future<void> markLiveAsrChoiceTouched();

  /// 首次补默认实时字幕：仅在已装档位、从未选择过（且用户从未手动操作过
  /// 实时字幕型号）时选用免下载的伪流式型号 `offline-pseudo`；否则直接
  /// 返回，不覆盖用户已有选择。幂等，不写 [ConfigKeys.liveAsrChoiceTouched]。
  Future<void> ensureLiveAsrDefault();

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
