/// RecorderStatus 与实时转写行跨 isolate 传输的编解码。
///
/// Android 前台服务的 TaskHandler isolate 与主 isolate 之间只允许传
/// 基础类型与 Map/List，因此录音状态与实时转写行以 JSON map 形式传输；
/// 本文件是该协议的唯一编解码处（纯函数，可独立测试）。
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
    EchoLog.warning(EchoTag.recorder, '录音状态跨 isolate 数据不是 Map，按 stopped 处理');
    return RecorderStatus.stopped;
  }
  final phaseName = data['phase'];
  final phase = RecorderPhase.values.where((p) => p.name == phaseName).firstOrNull;
  if (phase == null) {
    EchoLog.warning(EchoTag.recorder, '录音状态相位非法（$phaseName），按 stopped 处理');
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

/// 把一批实时转写行编码为可跨 isolate 传输的 map（字段与 LiveUtterance 一一对应）。
List<Map<String, Object?>> encodeLiveUtterances(List<LiveUtterance> lines) => [
  for (final line in lines)
    <String, Object?>{
      'speaker': line.speaker,
      'text': line.text,
      'startMs': line.start.inMilliseconds,
      'partial': line.partial,
    },
];

/// 把 [encodeLiveUtterances] 的产物解码回转写行；结构非法的条目跳过（不崩溃）。
List<LiveUtterance> decodeLiveUtterances(Object? data) {
  if (data is! List) {
    return const [];
  }
  final lines = <LiveUtterance>[];
  for (final item in data) {
    if (item is! Map) {
      continue;
    }
    final speaker = item['speaker'];
    final text = item['text'];
    final startMs = item['startMs'];
    final partial = item['partial'];
    if (speaker is! int || text is! String || startMs is! int || partial is! bool) {
      continue;
    }
    lines.add(
      LiveUtterance(
        speaker: speaker,
        text: text,
        start: Duration(milliseconds: startMs),
        partial: partial,
      ),
    );
  }
  return lines;
}
