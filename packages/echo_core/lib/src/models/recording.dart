/// 录音片段的领域模型：一条音频文件在业务层的元数据与处理状态。
///
/// 状态流转：recorded（写盘完成）→ denoised（降噪完成）→ completed（文字稿已保存）；
/// 任一环节失败进入 failed，等待后处理流水线下次重试。
library;

/// 片段后处理状态。
enum ProcessingStatus {
  /// 原始音频已写盘，尚未处理。
  recorded,

  /// 降噪版已生成。
  denoised,

  /// 文字稿已保存，处理完成。
  completed,

  /// 处理失败（error 说明原因），会被流水线重试。
  failed,
}

final class Recording {
  const Recording({
    required this.id,
    required this.startedAt,
    required this.duration,
    this.rawPath = '',
    this.denoisedPath,
    this.status = ProcessingStatus.recorded,
    this.error,
  });

  /// 由片段开始时间生成可排序的 id，如 `20260102-030405-006`。
  static String idFor(DateTime startedAt) =>
      '${_pad4(startedAt.year)}${_pad2(startedAt.month)}${_pad2(startedAt.day)}'
      '-${_pad2(startedAt.hour)}${_pad2(startedAt.minute)}${_pad2(startedAt.second)}'
      '-${_pad3(startedAt.millisecond)}';

  static String _pad2(int v) => v.toString().padLeft(2, '0');
  static String _pad3(int v) => v.toString().padLeft(3, '0');
  static String _pad4(int v) => v.toString().padLeft(4, '0');

  /// 片段 id，由 [idFor] 生成。
  final String id;

  /// 片段开始时间（含预录）。
  final DateTime startedAt;

  /// 片段时长（截断尾部静音后的实际时长）。
  final Duration duration;

  /// 原始 WAV 的绝对路径。空字符串表示原始文件已被保留策略清理。
  final String rawPath;

  /// 降噪 WAV 的绝对路径。null 表示尚未降噪；空字符串表示降噪文件已被清理。
  final String? denoisedPath;

  final ProcessingStatus status;

  /// 最近一次处理的错误说明；null 表示无错误。
  final String? error;

  DateTime get endedAt => startedAt.add(duration);

  Recording copyWith({
    ProcessingStatus? status,
    String? error,
    Duration? duration,
    String? rawPath,
    String? denoisedPath,
  }) => Recording(
    id: id,
    startedAt: startedAt,
    duration: duration ?? this.duration,
    rawPath: rawPath ?? this.rawPath,
    denoisedPath: denoisedPath ?? this.denoisedPath,
    status: status ?? this.status,
    error: error,
  );

  @override
  bool operator ==(Object other) =>
      other is Recording &&
      other.id == id &&
      other.startedAt == startedAt &&
      other.duration == duration &&
      other.rawPath == rawPath &&
      other.denoisedPath == denoisedPath &&
      other.status == status &&
      other.error == error;

  @override
  int get hashCode => Object.hash(id, startedAt, duration, rawPath, denoisedPath, status, error);

  @override
  String toString() => 'Recording($id, $status, ${duration.inMilliseconds}ms)';
}
