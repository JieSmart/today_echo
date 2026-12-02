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

/// [RecorderStatus.pauseReason] 的前缀：音频源启动失败导致的暂停。
///
/// 这类暂停往往源于设备级故障（如外接显示器熄灭断掉其麦克风），设备恢复后
/// 重试即可成功——控制器据此前缀识别「值得自动重试」的暂停，区别于磁盘不足
/// 等需要用户处理的暂停。
const String kAudioStartFailedPausePrefix = '无法启动音频输入';

/// [RecorderStatus.pauseReason] 的前缀：音频输入被系统中断导致的暂停。
///
/// 输入流自行结束（麦克风被系统掐断、设备被拔掉）或读取失败时，用户意图仍是
/// 继续监听；上层（桌面看门狗 / Android 前台服务）据此做退避重建，而不是把
/// 它当成用户主动停止。用户主动停止仍发 [RecorderPhase.stopped]，不会带这个前缀。
const String kAudioInterruptedPausePrefix = '音频输入中断';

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

/// 录制中实时转写的一行（LiveClip 的 TLine 流）。
///
/// [text] 是到目前为止的识别文本：partial=true 表示这句话还没说完
///（末尾还会继续追加字符），false 表示本行已定稿（说完一句/静音切分）。
final class LiveUtterance {
  const LiveUtterance({
    required this.speaker,
    required this.text,
    required this.start,
    this.partial = false,
  });

  /// 说话人编号（1 起；实时阶段可能尚未分离，用 1 占位）。
  final int speaker;

  /// 到目前为止的识别文本。
  final String text;

  /// 本行开始时刻（相对片段开头）。
  final Duration start;

  /// 本行是否还在增长中（界面据此画光标、提亮当前行）。
  final bool partial;

  LiveUtterance copyWith({String? text, bool? partial}) => LiveUtterance(
    speaker: speaker,
    text: text ?? this.text,
    start: start,
    partial: partial ?? this.partial,
  );

  @override
  bool operator ==(Object other) =>
      other is LiveUtterance &&
      other.speaker == speaker &&
      other.text == text &&
      other.start == start &&
      other.partial == partial;

  @override
  int get hashCode => Object.hash(speaker, text, start, partial);

  @override
  String toString() => 'LiveUtterance(s$speaker, ${partial ? '~' : ''}"$text")';
}

/// 自动录音的开关与状态。
abstract interface class RecorderController {
  RecorderStatus get current;
  Stream<RecorderStatus> get status;

  /// 录制中实时转写的文字流：每次识别有进展就发出当前片段的全部行
  ///（已定稿行 + 末尾一条 partial 行）。事件只在录音中产生；片段结束
  ///（回到监听 / 停止）时补发一次空表清屏，之后不再有事件。跨 isolate
  /// 实现由代理转发服务侧引擎的同名流。未安装实时字幕模型时录制全程
  /// 无事件（段末清屏除外）。
  Stream<List<LiveUtterance>> get liveTranscript;

  /// 输入音频的实时电平流（0..1，按约 10 Hz 节流；停止 / 暂停时补发 0）。
  ///
  /// 供界面画「正在收音」的实时波形；跨 isolate 实现（Android 前台服务）
  /// 由代理转发服务侧引擎的同名流。
  Stream<double> get levels;

  Future<void> startListening();
  Future<void> stopListening();

  /// 结束当前录音片段但继续监听（不打断监听，下一次人声会再触发新片段）。
  ///
  /// 录制中调用时按静音超时同样的口径收尾（裁尾部静音）并回到 listening；
  /// 未在录制（listening / paused / stopped）时是空操作。
  Future<void> finishSegment();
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
