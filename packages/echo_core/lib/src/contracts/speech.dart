/// 离线语音处理的契约：降噪、转写、说话人分离、模型管理。实现在 echo_speech（sherpa-onnx）。
library;

import '../models/transcript.dart';

/// 离线降噪：读入原始 WAV，生成降噪后的 WAV（GTCRN）。
abstract interface class Denoiser {
  Future<void> denoise({required String inputPath, required String outputPath});
}

/// 离线转写：把一段 WAV 转成带时间戳的句子（SenseVoice，自带标点）。
abstract interface class Transcriber {
  Future<List<Utterance>> transcribe(String wavPath);
}

/// 说话人分离：给出每段时间是谁在说话（pyannote 分段 + 声纹聚类）。
abstract interface class Diarizer {
  /// [numSpeakers] 已知人数时传入，未知时按聚类阈值自动判断。
  Future<List<SpeakerTurn>> diarize(String wavPath, {int? numSpeakers});
}

/// 模型的种类，每种对应一个需要下载的模型包。
enum SpeechModelKind { vad, asr, diarizationSegmentation, speakerEmbedding, denoise }

/// 模型下载进度。
final class ModelDownloadProgress {
  const ModelDownloadProgress(this.kind, this.receivedBytes, this.totalBytes);

  final SpeechModelKind kind;
  final int receivedBytes;

  /// 未知时为 -1。
  final int totalBytes;
}

/// 模型管理：首次启动时下载，之后从本地目录加载。模型不进代码仓库。
abstract interface class ModelManager {
  /// 所有模型是否都已就绪。
  Future<bool> isReady();

  /// 下载并解压缺失的模型，逐步汇报进度。已存在的跳过。
  Stream<ModelDownloadProgress> ensureAll();
}
