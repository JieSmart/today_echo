/// RecorderStatus 编解码测试：全相位往返、缺字段与非法值回落 stopped。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/services/recorder_status_codec.dart';

void main() {
  test('各相位往返编解码', () {
    final statuses = [
      RecorderStatus.stopped,
      const RecorderStatus(phase: RecorderPhase.listening),
      const RecorderStatus(
        phase: RecorderPhase.recording,
        currentRecordingId: '20261012-090000-000',
      ),
      RecorderStatus(
        phase: RecorderPhase.paused,
        pauseReason: '磁盘剩余空间不足',
        segmentStartedAt: DateTime(2026, 10, 12, 9, 0, 0),
      ),
    ];
    for (final status in statuses) {
      expect(decodeRecorderStatus(encodeRecorderStatus(status)), status);
    }
  });

  test('非 map 输入与未知相位按 stopped 处理', () {
    expect(decodeRecorderStatus(null), RecorderStatus.stopped);
    expect(decodeRecorderStatus('junk'), RecorderStatus.stopped);
    expect(decodeRecorderStatus({'phase': 'no-such-phase'}), RecorderStatus.stopped);
    expect(decodeRecorderStatus(const {}), RecorderStatus.stopped);
  });

  test('时间戳与字符串字段的类型容错', () {
    final status = decodeRecorderStatus({
      'phase': 'recording',
      'recordingId': 42,
      'startedAtMs': 'not-a-number',
      'pauseReason': 7,
    });
    expect(status.phase, RecorderPhase.recording);
    expect(status.currentRecordingId, isNull);
    expect(status.segmentStartedAt, isNull);
    expect(status.pauseReason, isNull);
  });

  test('实时转写行往返编解码', () {
    final lines = [
      const LiveUtterance(
        speaker: 1,
        text: '你好',
        start: Duration(milliseconds: 1250),
        partial: true,
      ),
      const LiveUtterance(speaker: 2, text: '今天天气不错', start: Duration(seconds: 3)),
      const LiveUtterance(speaker: 1, text: '', start: Duration.zero, partial: true),
    ];
    expect(decodeLiveUtterances(encodeLiveUtterances(lines)), lines);
  });

  test('实时转写行解码容错：非 List 返回空表，非法条目跳过', () {
    expect(decodeLiveUtterances(null), isEmpty);
    expect(decodeLiveUtterances('junk'), isEmpty);
    expect(
      decodeLiveUtterances([
        'junk',
        {'speaker': 1},
        {'speaker': 1, 'text': '好', 'startMs': 5, 'partial': true},
      ]),
      const [LiveUtterance(speaker: 1, text: '好', start: Duration(milliseconds: 5), partial: true)],
    );
  });
}
