/// 模型安装相关的领域模型：质量档位、环境检查报告、下载进度快照。
library;

/// 模型的种类，每种对应一组需要下载的文件。
///
/// [liveAsr] 是录制中实时字幕用的流式识别模型（三档共用同一组文件），
/// 随档位一起下载，但不参与「档位是否完整安装」的判定——老安装缺它时
/// 后处理照常工作，只是实时字幕不可用，模型页可单独补全。
enum SpeechModelKind {
  vad,
  asr,
  punctuation,
  diarizationSegmentation,
  speakerEmbedding,
  denoise,
  liveAsr,
}

/// 本地语音模型的质量档位。
enum ModelTier {
  /// 低：体积最小、最快，适合中低端安卓。Paraformer small + 独立标点模型。
  low,

  /// 中：默认推荐。SenseVoice，自带标点，中英混说友好。
  medium,

  /// 高：最准，支持术语表；体积约 1GB、速度较慢。Qwen3-ASR 0.6B。
  high,

  /// max：桌面推荐的最优精度档，支持术语表；Qwen3-ASR 1.7B int8 官方导出，
  /// 体积约 2.4GB。中英混说与方言之外场景精度最优，不进自动推荐、仅手工可选。
  max,
}

/// 某档的体积说明（字节）。
final class ModelTierInfo {
  const ModelTierInfo({
    required this.tier,
    required this.downloadBytes,
    required this.diskBytes,
    required this.supportsGlossary,
  });

  final ModelTier tier;

  /// 从零安装需要下载的总字节数。
  final int downloadBytes;

  /// 安装后在磁盘上的占用。逐文件下载、无需解压，因此与下载体积相同。
  final int diskBytes;

  /// 转写时能否直接使用术语表（热词）。
  final bool supportsGlossary;
}

/// 实时字幕模型的可选型号（目录项，供模型页展示）。
///
/// 实时字幕不随档位内置：模型页列出目录，用户自选一款；文件清单与下载地址
/// 在 echo_speech 的模型清单里，这里只带展示信息。
///
/// 除可下载的流式型号外，目录里有且仅有一个免下载的伪流式选项
/// （id `offline-pseudo`，常量在 echo_speech 的模型清单里）：它复用当前
/// 已装档位的离线识别模型，[downloadBytes] 恒 0、「已安装」恒 true。
final class LiveAsrOptionInfo {
  const LiveAsrOptionInfo({required this.id, required this.downloadBytes});

  /// 型号标识（如 `zipformer-xlarge`），同时是配置存储与模型目录键。
  final String id;

  /// 从零下载需要的总字节数。
  final int downloadBytes;
}

/// 下载源。
enum DownloadSource {
  /// k2-fsa/sherpa-onnx 的 GitHub Release（官方）。
  github,

  /// hf-mirror.com（Hugging Face 国内镜像）。
  hfMirror,

  /// ModelScope（魔搭社区；部分官方导出模型只在这里提供单文件直链）。
  modelScope,
}

/// 一个下载源的连通性探测结果。
final class SourceProbe {
  const SourceProbe({required this.source, this.latency, this.error});

  final DownloadSource source;

  /// 探测往返耗时；不可达时为 null。
  final Duration? latency;

  /// 不可达的原因（已本地化的简短说明）。
  final String? error;

  bool get reachable => error == null;
}

/// 单项检查的结论。
enum CheckLevel { ok, warning, blocked }

/// 环境检查报告。
final class EnvironmentReport {
  const EnvironmentReport({
    required this.platformLabel,
    required this.totalMemoryBytes,
    required this.freeDiskBytes,
    required this.probes,
    required this.recommended,
    required this.installed,
  });

  /// 如「macOS 26.6 · Apple M4 Pro」。
  final String platformLabel;

  /// 物理内存；读取失败时为 null。
  final int? totalMemoryBytes;

  /// 模型目录所在卷的剩余空间；读取失败时为 null。
  final int? freeDiskBytes;

  /// 各下载源连通性，可达的排前面；全部不可达时为 null。
  final List<SourceProbe> probes;

  /// 推荐档位。
  final ModelTier recommended;

  /// 当前已安装的档位。
  final ModelTier? installed;

  /// 第一个可达的下载源；全部不可达时为 null。
  SourceProbe? get bestSource {
    for (final p in probes) {
      if (p.reachable) return p;
    }
    return null;
  }

  CheckLevel get network => bestSource == null ? CheckLevel.blocked : CheckLevel.ok;

  CheckLevel get memory {
    final m = totalMemoryBytes;
    if (m == null) return CheckLevel.warning;
    return m < 3 * _gib ? CheckLevel.warning : CheckLevel.ok;
  }

  /// [needBytes] 为将要下载的字节数；安装后至少还要留出 1GB 给录音。
  CheckLevel diskFor(int needBytes) {
    final f = freeDiskBytes;
    if (f == null) return CheckLevel.warning;
    if (f < needBytes + reserveBytes) return CheckLevel.blocked;
    if (f < needBytes + 5 * _gib) return CheckLevel.warning;
    return CheckLevel.ok;
  }

  /// 安装模型后磁盘上至少要留给录音的空间。
  static const int reserveBytes = 1 * _gib;
}

const int _gib = 1024 * 1024 * 1024;

/// 下载中的一个文件。
enum FileState { waiting, downloading, verifying, done }

final class FileProgress {
  const FileProgress({
    required this.kind,
    required this.name,
    required this.totalBytes,
    required this.receivedBytes,
    required this.state,
  });

  /// 所属模型种类（界面上显示为「语音识别」「声纹」等）。
  final SpeechModelKind kind;

  /// 文件名（如 `model.int8.onnx`）。
  final String name;
  final int totalBytes;
  final int receivedBytes;
  final FileState state;
}

/// 下载进度快照：整体进度、速度、剩余时间与逐文件状态。
final class ModelDownloadSnapshot {
  const ModelDownloadSnapshot({
    required this.tier,
    required this.source,
    required this.files,
    required this.bytesPerSecond,
  });

  final ModelTier tier;
  final DownloadSource source;
  final List<FileProgress> files;

  /// 最近几秒的平滑下载速度；刚开始或已完成时为 0。
  final double bytesPerSecond;

  int get totalBytes => files.fold(0, (s, f) => s + f.totalBytes);
  int get receivedBytes => files.fold(0, (s, f) => s + f.receivedBytes);

  double get fraction => totalBytes == 0 ? 1 : receivedBytes / totalBytes;

  bool get isDone => files.every((f) => f.state == FileState.done);

  /// 按当前速度估算的剩余时间；速度未知时为 null。
  Duration? get remaining {
    if (isDone) return Duration.zero;
    if (bytesPerSecond <= 0) return null;
    final secs = (totalBytes - receivedBytes) / bytesPerSecond;
    return Duration(milliseconds: (secs * 1000).round());
  }

  FileProgress? get current {
    for (final f in files) {
      if (f.state == FileState.downloading || f.state == FileState.verifying) return f;
    }
    return null;
  }
}
