/// 每日总结测试：行格式、空天、飞书推送成功/失败、生成失败传播，以及调度器的
/// nextRunAfter 时间计算（未到/已过/正好等于/跨天）与 fake_async 驱动的触发与补跑。
library;

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:echo_core/echo_core.dart';
import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';

import 'fakes.dart';

class _Fixture {
  _Fixture() {
    service = DailySummaryService(
      recordings: recordings,
      transcripts: transcripts,
      summaries: summaries,
      generator: generator,
      dataDir: '/data',
      files: files,
      notifier: notifier,
      publisher: publisher,
      loadSettings: loadSettings,
    );
  }

  final recordings = MemoryRecordingRepository();
  final transcripts = MemoryTranscriptRepository();
  final summaries = MemorySummaryRepository();
  final generator = FakeSummaryGenerator();
  final files = MemoryTextFileWriter();
  final notifier = FakeNotifier();
  final publisher = FakeSummaryPublisher();
  AppSettings settings = const AppSettings();
  late final DailySummaryService service;

  Future<AppSettings> loadSettings() async => settings;

  /// 写入一个有文字稿的片段：09:30:10 开始，三句话。
  /// 默认已确认为正事（总结只收 confirmed，见 2026-10-13 产品定稿）。
  Future<void> addTranscribedRecording(
    String id, {
    TriageStatus triage = TriageStatus.confirmed,
  }) async {
    await recordings.upsert(
      Recording(
        id: id,
        startedAt: DateTime(2026, 10, 12, 9, 30, 10),
        duration: const Duration(minutes: 2),
        rawPath: '/raw/$id.wav',
        status: ProcessingStatus.completed,
        triage: triage,
      ),
    );
    await transcripts.save(
      Transcript(
        recordingId: id,
        utterances: const [
          Utterance(start: Duration.zero, end: Duration(seconds: 2), text: '你好', speaker: 1),
          Utterance(start: Duration(seconds: 5), end: Duration(seconds: 6), text: '嗯', speaker: 1),
          Utterance(
            start: Duration(seconds: 65),
            end: Duration(seconds: 67),
            text: '下午开会',
            speaker: 2,
          ),
        ],
      ),
    );
  }
}

void main() {
  group('DailySummaryService', () {
    test('行格式：[HH:mm:ss] 说话人 N：文本，时间 = startedAt + 句子 start', () async {
      final f = _Fixture();
      await f.addTranscribedRecording('r1');
      await f.service.generateNow(DateTime(2026, 10, 12));

      expect(f.generator.generated, hasLength(1));
      final call = f.generator.generated.single;
      expect(call.day, DateTime(2026, 10, 12));
      expect(call.segments, hasLength(1));
      expect(call.segments.single.startedAt, DateTime(2026, 10, 12, 9, 30, 10));
      expect(call.segments.single.lines, [
        '[09:30:10] 说话人 1：你好',
        '[09:30:15] 说话人 1：嗯',
        '[09:31:15] 说话人 2：下午开会',
      ]);
    });

    test('术语表随输入一起传给模型', () async {
      final f = _Fixture();
      f.settings = const AppSettings(glossary: ['GLM', 'sherpa-onnx']);
      await f.addTranscribedRecording('r1');
      await f.service.generateNow(DateTime(2026, 10, 12));
      expect(f.generator.generated.single.glossary, ['GLM', 'sherpa-onnx']);
    });

    test('正常总结：保存、写 markdown 文件、通知', () async {
      final f = _Fixture();
      await f.addTranscribedRecording('r1');
      final summary = await f.service.generateNow(DateTime(2026, 10, 12));

      expect(summary.day, DateTime(2026, 10, 12));
      expect(summary.markdown, contains('# 生成的总结'));
      expect(summary.feishuUrl, isNull);
      expect(await f.summaries.byDay(DateTime(2026, 10, 12)), summary);
      expect(f.files['/data/summaries/2026-10-12.md'], summary.markdown);
      expect(f.notifier.shown.single.body, contains('总结已生成'));
      expect(f.notifier.shown.single.title, contains('今日回响'));
    });

    test('空天：不调用模型，生成「今天没有录到对话」', () async {
      final f = _Fixture();
      final summary = await f.service.generateNow(DateTime(2026, 10, 12));

      expect(f.generator.generated, isEmpty);
      expect(summary.markdown, contains('今天没有录到对话'));
      expect(f.files['/data/summaries/2026-10-12.md'], summary.markdown);
      expect(f.notifier.shown.single.body, contains('没有录到对话'));
    });

    test('只有未转写的片段也按空天处理', () async {
      final f = _Fixture();
      await f.recordings.upsert(
        Recording(
          id: 'r1',
          startedAt: DateTime(2026, 10, 12, 9),
          duration: const Duration(seconds: 3),
          rawPath: '/raw/r1.wav',
        ),
      );
      await f.service.generateNow(DateTime(2026, 10, 12));
      expect(f.generator.generated, isEmpty);
    });

    test('总结只收 confirmed：pending/processing/rejected 片段全部排除', () async {
      final f = _Fixture();
      await f.addTranscribedRecording('confirmed1');
      await f.addTranscribedRecording('pending1', triage: TriageStatus.pending);
      await f.addTranscribedRecording('processing1', triage: TriageStatus.processing);
      await f.addTranscribedRecording('rejected1', triage: TriageStatus.rejected);
      await f.service.generateNow(DateTime(2026, 10, 12));

      expect(f.generator.generated.single.segments, hasLength(1));
      expect(
        f.generator.generated.single.segments.single.startedAt,
        DateTime(2026, 10, 12, 9, 30, 10),
      );
    });

    test('confirmed 但文字稿句子为空列表的片段也排除', () async {
      final f = _Fixture();
      await f.recordings.upsert(
        Recording(
          id: 'empty',
          startedAt: DateTime(2026, 10, 12, 9),
          duration: const Duration(seconds: 3),
          rawPath: '/raw/empty.wav',
          status: ProcessingStatus.completed,
          triage: TriageStatus.confirmed,
        ),
      );
      await f.transcripts.save(const Transcript(recordingId: 'empty', utterances: []));
      await f.service.generateNow(DateTime(2026, 10, 12));
      expect(f.generator.generated, isEmpty);
    });

    test('句子无说话人时省略「说话人 N：」前缀', () async {
      final f = _Fixture();
      await f.recordings.upsert(
        Recording(
          id: 'nospeaker',
          startedAt: DateTime(2026, 10, 12, 9, 30, 10),
          duration: const Duration(minutes: 2),
          rawPath: '/raw/nospeaker.wav',
          status: ProcessingStatus.completed,
          triage: TriageStatus.confirmed,
        ),
      );
      await f.transcripts.save(
        const Transcript(
          recordingId: 'nospeaker',
          utterances: [
            Utterance(start: Duration.zero, end: Duration(seconds: 2), text: '独自一人'),
            Utterance(
              start: Duration(seconds: 5),
              end: Duration(seconds: 6),
              text: '嗯',
              speaker: 2,
            ),
          ],
        ),
      );
      await f.service.generateNow(DateTime(2026, 10, 12));
      expect(f.generator.generated.single.segments.single.lines, [
        '[09:30:10] 独自一人',
        '[09:30:15] 说话人 2：嗯',
      ]);
    });

    test('markdown 写盘失败：总结仍落库，localPath 为 null，通知说明写入失败', () async {
      final f = _Fixture();
      f.files.error = 'disk full';
      final errors = <Object>[];
      final service = DailySummaryService(
        recordings: f.recordings,
        transcripts: f.transcripts,
        summaries: f.summaries,
        generator: f.generator,
        dataDir: '/data',
        files: f.files,
        notifier: f.notifier,
        publisher: f.publisher,
        loadSettings: f.loadSettings,
        onError: (error, _) => errors.add(error),
      );
      await f.addTranscribedRecording('r1');
      final summary = await service.generateNow(DateTime(2026, 10, 12));

      expect(summary.localPath, isNull);
      expect(await f.summaries.byDay(DateTime(2026, 10, 12)), summary);
      expect(f.notifier.shown.single.body, contains('本地文件写入失败'));
      expect(errors, isNotEmpty);
    });

    test('设置加载失败：回落默认设置继续生成', () async {
      final f = _Fixture();
      final errors = <Object>[];
      final service = DailySummaryService(
        recordings: f.recordings,
        transcripts: f.transcripts,
        summaries: f.summaries,
        generator: f.generator,
        dataDir: '/data',
        files: f.files,
        notifier: f.notifier,
        publisher: f.publisher,
        loadSettings: () async => throw StateError('settings unavailable'),
        onError: (error, _) => errors.add(error),
      );
      await f.addTranscribedRecording('r1');
      final summary = await service.generateNow(DateTime(2026, 10, 12));

      // 默认设置：飞书未开启、术语表为空。
      expect(summary.feishuUrl, isNull);
      expect(f.generator.generated.single.glossary, isEmpty);
      expect(summary.markdown, contains('# 生成的总结'));
      expect(errors, isNotEmpty);
    });

    test('飞书开启且推送成功：回填链接', () async {
      final f = _Fixture();
      f.settings = const AppSettings(feishuEnabled: true);
      await f.addTranscribedRecording('r1');
      final summary = await f.service.generateNow(DateTime(2026, 10, 12));

      expect(summary.feishuUrl, 'https://feishu.example/doc/1');
      expect((await f.summaries.byDay(DateTime(2026, 10, 12)))!.feishuUrl, isNotNull);
      expect(f.publisher.titles.single, contains('今日回响'));
      expect(f.notifier.shown.single.body, contains('已推送到飞书'));
    });

    test('飞书推送失败：本地保存不受影响，通知里说明', () async {
      final f = _Fixture();
      f.settings = const AppSettings(feishuEnabled: true);
      f.publisher.error = 'network error';
      await f.addTranscribedRecording('r1');
      final summary = await f.service.generateNow(DateTime(2026, 10, 12));

      expect(summary.feishuUrl, isNull);
      expect(summary.markdown, contains('# 生成的总结'));
      expect(f.files['/data/summaries/2026-10-12.md'], isNotNull);
      expect(await f.summaries.byDay(DateTime(2026, 10, 12)), summary);
      expect(f.notifier.shown.single.body, contains('推送失败'));
    });

    test('飞书开启但未配置推送器：通知里说明', () async {
      final f = _Fixture();
      f.settings = const AppSettings(feishuEnabled: true);
      f.publisher.error = 'unused';
      final service = DailySummaryService(
        recordings: f.recordings,
        transcripts: f.transcripts,
        summaries: f.summaries,
        generator: f.generator,
        dataDir: '/data',
        files: f.files,
        notifier: f.notifier,
        loadSettings: f.loadSettings,
      );
      await f.addTranscribedRecording('r1');
      await service.generateNow(DateTime(2026, 10, 12));
      expect(f.notifier.shown.single.body, contains('未配置飞书'));
    });

    test('模型生成失败向外抛出，且不落库不写文件', () async {
      final f = _Fixture();
      f.generator.error = 'llm down';
      await f.addTranscribedRecording('r1');
      await expectLater(f.service.generateNow(DateTime(2026, 10, 12)), throwsA(anything));
      expect(f.files.files, isEmpty);
      expect(await f.summaries.byDay(DateTime(2026, 10, 12)), isNull);
      expect(f.notifier.shown, isEmpty);
    });
  });

  group('nextRunAfter', () {
    test('今天的时间点未到 → 今天', () {
      expect(
        SummaryScheduler.nextRunAfter(DateTime(2026, 10, 12, 10), 22, 30),
        DateTime(2026, 10, 12, 22, 30),
      );
    });

    test('今天的时间点已过 → 明天', () {
      expect(
        SummaryScheduler.nextRunAfter(DateTime(2026, 10, 12, 23), 22, 30),
        DateTime(2026, 10, 13, 22, 30),
      );
    });

    test('正好等于当前时刻 → 明天', () {
      expect(
        SummaryScheduler.nextRunAfter(DateTime(2026, 10, 12, 22, 30), 22, 30),
        DateTime(2026, 10, 13, 22, 30),
      );
    });

    test('跨月与跨年', () {
      expect(
        SummaryScheduler.nextRunAfter(DateTime(2026, 10, 31, 23), 0, 0),
        DateTime(2026, 11, 1, 0, 0),
      );
      expect(
        SummaryScheduler.nextRunAfter(DateTime(2026, 12, 31, 23), 0, 0),
        DateTime(2027, 1, 1, 0, 0),
      );
    });
  });

  group('SummaryScheduler（fake_async 驱动）', () {
    test('到点触发并为次日自动重排', () {
      // 从 2026-10-12 21:30 开始，经过 22:00 触发一次，次日 22:00 再触发一次。
      FakeAsync(initialTime: DateTime(2026, 10, 12, 21, 30)).run((async) {
        final fired = <DateTime>[];
        final scheduler = SummaryScheduler(
          loadSettings: () async => const AppSettings(summaryHour: 22),
          onTrigger: (day) async => fired.add(day),
          summaries: MemorySummaryRepository(),
        );
        unawaited(scheduler.start());
        async.elapse(const Duration(hours: 1));
        expect(fired, hasLength(1));
        expect(fired.single, DateTime(2026, 10, 12));
        async.elapse(const Duration(hours: 24));
        expect(fired, hasLength(2));
        expect(fired[1], DateTime(2026, 10, 13));
        scheduler.stop();
        async.elapse(const Duration(days: 2));
        expect(fired, hasLength(2));
      });
    });

    test('启动补跑：今天的时间点已过且当天没有总结 → 立即生成', () {
      FakeAsync(initialTime: DateTime(2026, 10, 12, 23)).run((async) {
        final fired = <DateTime>[];
        final scheduler = SummaryScheduler(
          loadSettings: () async => const AppSettings(summaryHour: 22),
          onTrigger: (day) async => fired.add(day),
          summaries: MemorySummaryRepository(),
        );
        unawaited(scheduler.start());
        async.flushMicrotasks();
        expect(fired, hasLength(1));
        expect(fired.single, DateTime(2026, 10, 12));
        scheduler.stop();
      });
    });

    test('启动补跑：今天的时间点未到则不补跑', () {
      FakeAsync(initialTime: DateTime(2026, 10, 12, 10)).run((async) {
        final fired = <DateTime>[];
        final scheduler = SummaryScheduler(
          loadSettings: () async => const AppSettings(summaryHour: 22),
          onTrigger: (day) async => fired.add(day),
          summaries: MemorySummaryRepository(),
        );
        unawaited(scheduler.start());
        async.flushMicrotasks();
        expect(fired, isEmpty);
        scheduler.stop();
      });
    });

    test('今天已有总结时不补跑', () {
      FakeAsync(initialTime: DateTime(2026, 10, 12, 23)).run((async) {
        final summaries = MemorySummaryRepository();
        unawaited(
          summaries.save(
            DailySummary(day: DateTime(2026, 10, 12), markdown: '已生成', createdAt: clock.now()),
          ),
        );
        final fired = <DateTime>[];
        final scheduler = SummaryScheduler(
          loadSettings: () async => const AppSettings(summaryHour: 22),
          onTrigger: (day) async => fired.add(day),
          summaries: summaries,
        );
        unawaited(scheduler.start());
        async.flushMicrotasks();
        expect(fired, isEmpty);
        scheduler.stop();
      });
    });

    test('触发动作抛错不影响继续调度', () {
      FakeAsync(initialTime: DateTime(2026, 10, 12, 21, 30)).run((async) {
        final fired = <DateTime>[];
        final scheduler = SummaryScheduler(
          loadSettings: () async => const AppSettings(summaryHour: 22),
          onTrigger: (day) async {
            fired.add(day);
            throw StateError('boom');
          },
          summaries: MemorySummaryRepository(),
        );
        unawaited(scheduler.start());
        async.elapse(const Duration(hours: 1));
        expect(fired, hasLength(1));
        async.elapse(const Duration(hours: 24));
        expect(fired, hasLength(2));
        scheduler.stop();
      });
    });
  });
}
