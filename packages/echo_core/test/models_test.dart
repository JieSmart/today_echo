/// 领域模型与配置的单元测试：id 生成、时长换算、设置的 JSON 往返与容错。
library;

import 'package:echo_core/echo_core.dart';
import 'package:test/test.dart';

void main() {
  group('Recording', () {
    test('idFor 生成可排序、补零的 id', () {
      expect(Recording.idFor(DateTime(2026, 1, 2, 3, 4, 5, 6)), '20260102-030405-006');
    });

    test('endedAt = startedAt + duration', () {
      final r = Recording(
        id: 'x',
        startedAt: DateTime(2026, 10, 12, 9),
        duration: const Duration(minutes: 3),
        rawPath: '/a.wav',
      );
      expect(r.endedAt, DateTime(2026, 10, 12, 9, 3));
    });

    test('copyWith 只改指定字段，error 未传时被清空', () {
      final r = Recording(
        id: 'x',
        startedAt: DateTime(2026),
        duration: Duration.zero,
        rawPath: '/a.wav',
        status: ProcessingStatus.failed,
        error: 'boom',
      );
      final r2 = r.copyWith(status: ProcessingStatus.recorded);
      expect(r2.status, ProcessingStatus.recorded);
      expect(r2.error, isNull);
      expect(r2.rawPath, '/a.wav');
    });
  });

  group('RecorderConfig', () {
    test('默认值符合需求', () {
      const c = RecorderConfig();
      expect(c.sampleRate, 16000);
      expect(c.silenceTimeout, const Duration(minutes: 5));
      expect(c.preRoll, const Duration(seconds: 5));
      expect(c.maxSegment, const Duration(minutes: 60));
    });

    test('samplesOf 按采样率换算', () {
      const c = RecorderConfig();
      expect(c.samplesOf(const Duration(seconds: 1)), 16000);
      expect(c.samplesOf(const Duration(milliseconds: 500)), 8000);
    });

    test('copyWith 修改静音超时', () {
      final c = const RecorderConfig().copyWith(silenceTimeout: const Duration(minutes: 2));
      expect(c.silenceTimeout, const Duration(minutes: 2));
      expect(c.preRoll, const Duration(seconds: 5));
    });
  });

  group('AppSettings', () {
    test('JSON 往返保持一致', () {
      const s = AppSettings(silenceTimeoutMinutes: 3, glossary: ['Flutter', 'sherpa-onnx']);
      final back = AppSettings.fromJson(s.toJson());
      expect(back.toJson(), s.toJson());
    });

    test('缺失或类型错误的字段回落到默认值', () {
      final s = AppSettings.fromJson({
        'summaryHour': 'oops',
        'glossary': [1, 'GLM'],
      });
      expect(s.summaryHour, 22);
      expect(s.glossary, ['GLM']);
      expect(s.silenceTimeoutMinutes, 5);
    });
  });

  test('Transcript.plainText 按行拼接', () {
    const t = Transcript(
      recordingId: 'r',
      utterances: [
        Utterance(start: Duration.zero, end: Duration(seconds: 1), text: '你好'),
        Utterance(start: Duration(seconds: 1), end: Duration(seconds: 2), text: 'world'),
      ],
    );
    expect(t.plainText, '你好\nworld');
  });

  test('AppIdentity 使用 cn.jiedev 前缀', () {
    expect(AppIdentity.org, 'cn.jiedev');
  });
}
