/// 录音片段的领域模型：一段由 VAD 触发并落盘的 WAV。
library;

/// 片段在后处理流水线中的状态。
enum ProcessingStatus {
  /// 已落盘，尚未降噪。
  recorded,

  /// 已降噪，尚未转写。
  denoised,

  /// 已转写完成（完整流水线走完）。
  transcribed,

  /// 任一环节失败。
  failed,
}

final class Recording {
  const Recording({
    required this.id,
    required this.startedAt,
    this.duration = Duration.zero,
    this.status = ProcessingStatus.recorded,
    required this.rawPath,
    this.denoisedPath,
    this.error,
  });

  /// 从开始时间生成可排序、补零的片段 id，如 `20260102-030405-006`。
  static String idFor(DateTime startedAt) {
    // 毫秒部分补零到 3 位，保证同秒内 id 单调。
    final ms = startedAt.millisecond.toString().padLeft(3, '0');
    return '${_y(startedAt)}'
        '${_p(startedAt.month)}${_p(startedAt.day)}-'
        '${_p(startedAt.hour)}${_p(startedAt.minute)}${_p(startedAt.second)}-'
        '$ms';
  }

  static String _y(DateTime t) => t.year.toString().padLeft(4, '0');

  static String _p(int v) => v.toString().padLeft(2, '0');

  /// 片段唯一 id（同时是 WAV 文件名主干），默认由 [idFor] 生成。
  final String id;

  /// 开始时间（含预录），本地时区。
  final DateTime startedAt;

  /// 录音时长。
  final Duration duration;

  final ProcessingStatus status;

  /// 原始 WAV 的绝对路径。
  final String rawPath;

  /// 降噪 WAV 的绝对路径，尚未降噪时为 null。
  final String? denoisedPath;

  /// 失败时的原因说明。
  final String? error;

  DateTime get endedAt => startedAt.add(duration);

  /// [error] 未显式传入时清空（如从 failed 改回 recorded）。
  Recording copyWith({
    String? id,
    DateTime? startedAt,
    Duration? duration,
    ProcessingStatus? status,
    String? rawPath,
    String? denoisedPath,
    String? error,
  }) => Recording(
    id: id ?? this.id,
    startedAt: startedAt ?? this.startedAt,
    duration: duration ?? this.duration,
    status: status ?? this.status,
    rawPath: rawPath ?? this.rawPath,
    denoisedPath: denoisedPath ?? this.denoisedPath,
    error: error,
  );

  @override
  bool operator ==(Object other) =>
      other is Recording &&
      other.id == id &&
      other.startedAt == startedAt &&
      other.duration == duration &&
      other.status == status &&
      other.rawPath == rawPath &&
      other.denoisedPath == denoisedPath &&
      other.error == error;

  @override
  int get hashCode => Object.hash(id, startedAt, duration, status, rawPath, denoisedPath, error);

  @override
  String toString() => 'Recording($id, $status)';
}
