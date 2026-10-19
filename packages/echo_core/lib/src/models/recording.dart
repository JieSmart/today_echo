/// 录音片段的领域模型：一条音频文件在业务层的元数据与处理状态。
///
/// 状态流转：recorded（写盘完成）→ denoised（降噪完成）→ completed（文字稿已保存）；
/// 任一环节失败进入 failed，等待后处理流水线下次重试。
/// completed 之后由任务意义三分类接管（[TriageStatus]，见 triage.dart）。
library;

import 'triage.dart';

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
    this.triage = TriageStatus.processing,
    this.triageNote,
    this.trashedAt,
    this.trashRetentionDays,
    this.title,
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

  /// 任务意义三分类的归置状态；[ProcessingStatus.completed] 之前恒为
  /// [TriageStatus.processing]。
  final TriageStatus triage;

  /// 三分类附注（如「判定第 1 次请求失败，自动重试中」）；null 表示无附注。
  final String? triageNote;

  /// 进入「最近删除」的时刻；仅 [TriageStatus.rejected] 时非 null。
  final DateTime? trashedAt;

  /// 进「最近删除」时适用的保留天数；仅 [TriageStatus.rejected] 时非 null。
  final int? trashRetentionDays;

  /// 片段标题（大模型判定时生成的一句话概括，如「晨会对齐 · 华北大区交付排期」）；
  /// 判定完成前为 null，界面可用兜底文案。
  final String? title;

  DateTime get endedAt => startedAt.add(duration);

  /// 「最近删除」到期信息；只在 triage == rejected 时有效
  /// （恢复/改判后 trashedAt 残留也不算数）。
  TrashSchedule? get trashSchedule => trashedAt == null || triage != TriageStatus.rejected
      ? null
      : TrashSchedule(
          trashedAt: trashedAt!,
          retentionDays: trashRetentionDays ?? 30,
        );

  /// 状态与三分类附注的联合拷贝。
  ///
  /// [clearTriageMeta] 为 true 时清空 triageNote / trashedAt / trashRetentionDays
  /// （恢复、改判时用）；否则 triageNote 缺省保留原值。
  /// [clearError] 为 true 时清空处理错误；未传时保留原值（归置更新不会抹掉
  /// 「降噪失败」等既有说明）。
  Recording copyWith({
    ProcessingStatus? status,
    String? error,
    bool clearError = false,
    Duration? duration,
    String? rawPath,
    String? denoisedPath,
    TriageStatus? triage,
    String? triageNote,
    bool clearTriageMeta = false,
    String? title,
  }) => Recording(
    id: id,
    startedAt: startedAt,
    duration: duration ?? this.duration,
    rawPath: rawPath ?? this.rawPath,
    denoisedPath: denoisedPath ?? this.denoisedPath,
    status: status ?? this.status,
    error: clearError ? null : (error ?? this.error),
    triage: triage ?? this.triage,
    triageNote: clearTriageMeta ? null : (triageNote ?? this.triageNote),
    trashedAt: clearTriageMeta ? null : trashedAt,
    trashRetentionDays: clearTriageMeta ? null : trashRetentionDays,
    title: title ?? this.title,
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
      other.error == error &&
      other.triage == triage &&
      other.triageNote == triageNote &&
      other.trashedAt == trashedAt &&
      other.trashRetentionDays == trashRetentionDays &&
      other.title == title;

  @override
  int get hashCode => Object.hash(
        id,
        startedAt,
        duration,
        rawPath,
        denoisedPath,
        status,
        error,
        triage,
        triageNote,
        trashedAt,
        trashRetentionDays,
        title,
      );

  @override
  String toString() =>
      'Recording($id, $status, triage: $triage, ${duration.inMilliseconds}ms)';
}
