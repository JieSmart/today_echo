/// 控制契约的有逻辑边界：暂停原因前缀、状态等值、实时行 copyWith、后处理
/// 进度 isBusy/idle。枚举与纯字段不重复硬凑。
library;

import 'package:echo_core/echo_core.dart';
import 'package:test/test.dart';

void main() {
  group('暂停原因', () {
    test('音频启动失败前缀是稳定契约，可被控制器识别为可自动重试', () {
      expect(kAudioStartFailedPausePrefix, '无法启动音频输入');
      final status = RecorderStatus(
        phase: RecorderPhase.paused,
        pauseReason: '$kAudioStartFailedPausePrefix：microphone busy',
      );
      expect(status.pauseReason, startsWith(kAudioStartFailedPausePrefix));
      expect(status.pauseReason, contains('microphone busy'));
    });

    test('磁盘不足等用户需处理的暂停不带该前缀，不会被自动重试', () {
      const status = RecorderStatus(
        phase: RecorderPhase.paused,
        pauseReason: '磁盘剩余空间不足（剩余 10 字节，低于阈值 100 字节）',
      );
      expect(status.pauseReason, isNot(startsWith(kAudioStartFailedPausePrefix)));
    });

    test('paused 状态保留原因；恢复 listening 时原因必须清空', () {
      const paused = RecorderStatus(phase: RecorderPhase.paused, pauseReason: '磁盘剩余空间不足');
      const listening = RecorderStatus(phase: RecorderPhase.listening);
      expect(paused.pauseReason, isNotNull);
      expect(listening.pauseReason, isNull);
      expect(paused, isNot(listening));
    });
  });

  group('RecorderStatus 等值', () {
    final started = DateTime(2026, 10, 12, 9);
    test('同阶段但片段/开始时间/原因不同则不相等', () {
      final base = RecorderStatus(
        phase: RecorderPhase.recording,
        currentRecordingId: 'r1',
        segmentStartedAt: started,
      );
      expect(base, base);
      expect(base, isNot(base == const RecorderStatus(phase: RecorderPhase.recording)));
      expect(
        base,
        isNot(
          RecorderStatus(
            phase: RecorderPhase.recording,
            currentRecordingId: 'r2',
            segmentStartedAt: started,
          ),
        ),
      );
      expect(
        base,
        isNot(
          RecorderStatus(
            phase: RecorderPhase.recording,
            currentRecordingId: 'r1',
            segmentStartedAt: started.add(const Duration(seconds: 1)),
          ),
        ),
      );
    });

    test('stopped 常量只含阶段，不带残留片段', () {
      expect(RecorderStatus.stopped.phase, RecorderPhase.stopped);
      expect(RecorderStatus.stopped.currentRecordingId, isNull);
      expect(RecorderStatus.stopped.pauseReason, isNull);
    });
  });

  group('LiveUtterance', () {
    test('copyWith 可改 text/partial，speaker/start 保留', () {
      const line = LiveUtterance(speaker: 2, text: '你', start: Duration(seconds: 3), partial: true);
      final grown = line.copyWith(text: '你好');
      expect(grown.text, '你好');
      expect(grown.partial, isTrue);
      expect(grown.speaker, 2);
      expect(grown.start, const Duration(seconds: 3));
      expect(line.copyWith(partial: false).partial, isFalse);
    });

    test('partial 不同即不相等（界面据此画光标/提亮）', () {
      const partial = LiveUtterance(speaker: 1, text: '同一句', start: Duration.zero, partial: true);
      final finalLine = partial.copyWith(partial: false);
      expect(partial, isNot(finalLine));
      expect(partial.copyWith(), partial);
      expect(partial.hashCode, partial.copyWith().hashCode);
    });

    test('默认 partial=false（定稿行）', () {
      const line = LiveUtterance(speaker: 1, text: '完', start: Duration.zero);
      expect(line.partial, isFalse);
    });
  });

  group('PipelineProgress', () {
    test('idle 不是 busy；有当前片段才是 busy，即使 pending 为 0', () {
      expect(PipelineProgress.idle.pending, 0);
      expect(PipelineProgress.idle.isBusy, isFalse);
      expect(const PipelineProgress(pending: 3).isBusy, isFalse);
      expect(const PipelineProgress(pending: 0, currentRecordingId: 'r').isBusy, isTrue);
    });

    test('等值包含 pending 与 currentRecordingId', () {
      expect(
        const PipelineProgress(pending: 2, currentRecordingId: 'r'),
        const PipelineProgress(pending: 2, currentRecordingId: 'r'),
      );
      expect(
        const PipelineProgress(pending: 2, currentRecordingId: 'r'),
        isNot(const PipelineProgress(pending: 2, currentRecordingId: 's')),
      );
      expect(
        const PipelineProgress(pending: 2, currentRecordingId: 'r'),
        isNot(const PipelineProgress(pending: 1, currentRecordingId: 'r')),
      );
    });
  });
}
