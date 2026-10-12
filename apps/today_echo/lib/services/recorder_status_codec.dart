/// RecorderStatus 与跨 isolate JSON 的编解码。
///
/// Android 前台服务的 TaskHandler isolate 与主 isolate 之间只允许传
/// 基础类型与 Map/List，因此录音状态以 JSON map 形式传输；本文件是该
/// 协议的唯一编解码处（纯函数，可独立测试）。
library;

import 'package:echo_core/echo_core.dart';

/// 把 [RecorderStatus] 编码为可跨 isolate 传输的 map。
Map<String, Object?> encodeRecorderStatus(RecorderStatus status) => <String, Object?>{
  'phase': status.phase.name,
  'recordingId': status.currentRecordingId,
  'startedAtMs': status.segmentStartedAt?.millisecondsSinceEpoch,
  'pauseReason': status.pauseReason,
};

/// 把 [encodeRecorderStatus] 的产物解码回 [RecorderStatus]。
///
/// 缺字段或非法枚举值时按 stopped 处理（宁可重置也不崩溃）。
RecorderStatus decodeRecorderStatus(Object? data) {
  if (data is! Map) {
    return RecorderStatus.stopped;
  }
  final phaseName = data['phase'];
  final phase = RecorderPhase.values.where((p) => p.name == phaseName).firstOrNull;
  if (phase == null) {
    return RecorderStatus.stopped;
  }
  final recordingId = data['recordingId'];
  final startedAtMs = data['startedAtMs'];
  final pauseReason = data['pauseReason'];
  return RecorderStatus(
    phase: phase,
    currentRecordingId: recordingId is String ? recordingId : null,
    segmentStartedAt: startedAtMs is int ? DateTime.fromMillisecondsSinceEpoch(startedAtMs) : null,
    pauseReason: pauseReason is String ? pauseReason : null,
  );
}
