/// 界面与后台服务之间的控制契约：录音状态、后处理进度、手动触发总结。
///
/// 界面层（apps/today_echo/lib/ui）只依赖这些接口，不直接接触录音引擎实现。
library;

import '../models/daily_summary.dart';

enum RecorderPhase {
  /// 未在监听（用户关闭或尚未授权）。
  stopped,

  /// 正在监听，等待人声。
  listening,

  /// 检测到人声，正在写入录音片段。
  recording,

  /// 因磁盘空间不足等原因暂停监听。
  paused,
}

final class RecorderStatus {
  const RecorderStatus({
    required this.phase,
    this.currentRecordingId,
    this.segmentStartedAt,
    this.pauseReason,
  });

  static const stopped = RecorderStatus(phase: RecorderPhase.stopped);

  final RecorderPhase phase;

  /// 录音中时，当前片段的 id。
  final String? currentRecordingId;

  /// 录音中时，当前片段的开始时间（含预录）。
  final DateTime? segmentStartedAt;

  /// 暂停时的原因说明（如「磁盘剩余空间不足」）。
  final String? pauseReason;

  @override
  bool operator ==(Object other) =>
      other is RecorderStatus &&
      other.phase == phase &&
      other.currentRecordingId == currentRecordingId &&
      other.segmentStartedAt == segmentStartedAt &&
      other.pauseReason == pauseReason;

  @override
  int get hashCode => Object.hash(phase, currentRecordingId, segmentStartedAt, pauseReason);

  @override
  String toString() => 'RecorderStatus($phase, $currentRecordingId)';
}

/// 自动录音的开关与状态。
abstract interface class RecorderController {
  RecorderStatus get current;
  Stream<RecorderStatus> get status;

  /// 输入音频的实时电平流（0..1，按约 10 Hz 节流；停止 / 暂停时补发 0）。
  ///
  /// 供界面画「正在收音」的实时波形；跨 isolate 实现（Android 前台服务）
  /// 由代理转发服务侧引擎的同名流。
  Stream<double> get levels;

  Future<void> startListening();
  Future<void> stopListening();
}

/// 后处理（降噪 → 转写 → 说话人分离）的进度。
final class PipelineProgress {
  const PipelineProgress({required this.pending, this.currentRecordingId});

  static const idle = PipelineProgress(pending: 0);

  /// 还剩多少个片段待处理（含正在处理的）。
  final int pending;
  final String? currentRecordingId;

  bool get isBusy => currentRecordingId != null;

  @override
  bool operator ==(Object other) =>
      other is PipelineProgress &&
      other.pending == pending &&
      other.currentRecordingId == currentRecordingId;

  @override
  int get hashCode => Object.hash(pending, currentRecordingId);

  @override
  String toString() => 'PipelineProgress(pending: $pending, current: $currentRecordingId)';
}

abstract interface class PipelineController {
  Stream<PipelineProgress> get progress;

  /// 立即处理所有待处理片段（忽略「仅充电时处理」的限制）。
  Future<void> runNow();
}

abstract interface class SummaryController {
  /// 立即为某天生成（或重新生成）总结并按设置推送。
  Future<DailySummary> generateNow(DateTime day);
}
