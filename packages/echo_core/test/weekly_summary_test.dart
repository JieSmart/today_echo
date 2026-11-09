/// 每周总结测试：空周占位、输入组装（本周各天日总结）、落盘路径、存库、
/// 飞书推送、生成失败传播与周归一化纯函数。
library;

import 'package:echo_core/echo_core.dart';
import 'package:test/test.dart';

import 'fakes.dart';

class _Fixture {
  _Fixture() {
    service = WeeklySummaryService(
      dailySummaries: dailySummaries,
      weeklySummaries: weeklySummaries,
      generator: generator,
      dataDir: '/data',
      files: files,
      notifier: notifier,
      publisher: publisher,
      loadSettings: loadSettings,
    );
  }

  final dailySummaries = MemorySummaryRepository();
  final weeklySummaries = MemoryWeeklySummaryRepository();
  final generator = FakeSummaryGenerator();
  final files = MemoryTextFileWriter();
  final notifier = FakeNotifier();
  final publisher = FakeSummaryPublisher();
  AppSettings settings = const AppSettings();
  late final WeeklySummaryService service;

  Future<AppSettings> loadSettings() async => settings;

  /// 播种一份日总结（2026-10-12 是周一）。
  Future<void> addDaily(DateTime day, {String markdown = '# 日总结\n\n- 要点'}) async {
    await dailySummaries.save(
      DailySummary(day: day, markdown: markdown, createdAt: DateTime(2026, 10, 12, 22)),
    );
  }
}

void main() {
  // 2026-10-12 是周一；所在周 = 10-12（一）… 10-18（日）。
  final monday = DateTime(2026, 10, 12);

  group('WeeklySummaryService', () {
    test('本周没有任何日总结：不调用模型，生成占位并落库落盘', () async {
      final f = _Fixture();
      final summary = await f.service.generateWeek(monday);

      expect(f.generator.generated, isEmpty);
      expect(summary.markdown, contains('本周没有总结'));
      expect(summary.model, isEmpty);
      expect(await f.weeklySummaries.byWeekStart(monday), summary);
      expect(f.files['/data/summaries/weekly-2026-10-12.md'], summary.markdown);
      expect(f.notifier.shown.single.body, contains('本周没有总结'));
    });

    test('有日总结：按天组装输入，调用模型并保存（model 取设置里的模型名）', () async {
      final f = _Fixture();
      f.settings = const AppSettings(llmModel: 'glm-4.7');
      await f.addDaily(monday);
      await f.addDaily(DateTime(2026, 10, 14), markdown: '# 周三总结\n\n- 联调');
      // 上周一的日总结不属于本周，不得进输入。
      await f.addDaily(DateTime(2026, 10, 5));

      final summary = await f.service.generateWeek(monday);

      expect(f.generator.generated, hasLength(1));
      final call = f.generator.generated.single;
      expect(call.day, monday);
      expect(call.segments, hasLength(2));
      expect(call.segments[0].startedAt, monday);
      expect(call.segments[0].lines.first, '## 2026-10-12 的每日总结');
      expect(call.segments[0].lines, contains('# 日总结'));
      expect(call.segments[1].lines.first, '## 2026-10-14 的每日总结');
      expect(call.segments[1].lines, contains('- 联调'));
      // 日总结正文里的空行被压缩掉（行式输入不带空行）。
      expect(call.segments[0].lines, isNot(contains('')));

      expect(summary.markdown, contains('# 本周回响 · 10月12日—10月18日'));
      expect(summary.markdown, contains('# 生成的总结'));
      expect(summary.model, f.settings.llmModel);
      expect(await f.weeklySummaries.byWeekStart(monday), summary);
      expect(f.files['/data/summaries/weekly-2026-10-12.md'], summary.markdown);
      expect(f.notifier.shown.single.body, contains('已生成'));
      expect(f.notifier.shown.single.title, contains('本周回响'));
    });

    test('weekStart 传周中某天也归一到周一（文件与存库同键）', () async {
      final f = _Fixture();
      await f.addDaily(monday);

      final summary = await f.service.generateWeek(DateTime(2026, 10, 16, 15, 30)); // 周五。

      expect(summary.weekStart, monday);
      expect(f.files['/data/summaries/weekly-2026-10-12.md'], summary.markdown);
      expect(await f.weeklySummaries.byWeekStart(monday), summary);
    });

    test('术语表随输入一起传给模型', () async {
      final f = _Fixture();
      f.settings = const AppSettings(glossary: ['GLM', 'sherpa-onnx']);
      await f.addDaily(monday);
      await f.service.generateWeek(monday);
      expect(f.generator.generated.single.glossary, ['GLM', 'sherpa-onnx']);
    });

    test('同周重复生成覆盖，不新建条目', () async {
      final f = _Fixture();
      await f.addDaily(monday);
      await f.service.generateWeek(monday);
      await f.service.generateWeek(monday);

      expect(f.generator.generated, hasLength(2));
      // 覆盖同一周（内存仓库按周一键存）。
      expect(await f.weeklySummaries.byWeekStart(monday), isNotNull);
    });

    test('markdown 写盘失败：周总结仍落库，localPath 为 null，通知说明', () async {
      final f = _Fixture();
      f.files.error = 'disk full';
      final errors = <Object>[];
      final service = WeeklySummaryService(
        dailySummaries: f.dailySummaries,
        weeklySummaries: f.weeklySummaries,
        generator: f.generator,
        dataDir: '/data',
        files: f.files,
        notifier: f.notifier,
        publisher: f.publisher,
        loadSettings: f.loadSettings,
        onError: (error, _) => errors.add(error),
      );
      await f.addDaily(monday);
      final summary = await service.generateWeek(monday);

      expect(summary.localPath, isNull);
      expect(await f.weeklySummaries.byWeekStart(monday), summary);
      expect(f.notifier.shown.single.body, contains('本地文件写入失败'));
      expect(errors, isNotEmpty);
    });

    test('飞书开启且推送成功：回填链接', () async {
      final f = _Fixture();
      f.settings = const AppSettings(feishuEnabled: true);
      await f.addDaily(monday);
      final summary = await f.service.generateWeek(monday);

      expect(summary.feishuUrl, 'https://feishu.example/doc/1');
      expect((await f.weeklySummaries.byWeekStart(monday))!.feishuUrl, isNotNull);
      expect(f.publisher.titles.single, contains('本周回响'));
      expect(f.notifier.shown.single.body, contains('已推送到飞书'));
    });

    test('飞书推送失败：本地保存不受影响，通知里说明', () async {
      final f = _Fixture();
      f.settings = const AppSettings(feishuEnabled: true);
      f.publisher.error = 'network error';
      await f.addDaily(monday);
      final summary = await f.service.generateWeek(monday);

      expect(summary.feishuUrl, isNull);
      expect(f.files['/data/summaries/weekly-2026-10-12.md'], isNotNull);
      expect(await f.weeklySummaries.byWeekStart(monday), summary);
      expect(f.notifier.shown.single.body, contains('推送失败'));
    });

    test('模型生成失败向外抛出，且不落库不写文件', () async {
      final f = _Fixture();
      f.generator.error = 'llm down';
      await f.addDaily(monday);
      await expectLater(f.service.generateWeek(monday), throwsA(anything));
      expect(f.files.files, isEmpty);
      expect(await f.weeklySummaries.byWeekStart(monday), isNull);
      expect(f.notifier.shown, isEmpty);
    });
  });

  group('weekStartOf / formatWeekRange', () {
    test('周一归一到自身；周日归一回同周周一', () {
      expect(weekStartOf(DateTime(2026, 10, 12)), DateTime(2026, 10, 12));
      expect(weekStartOf(DateTime(2026, 10, 18, 23, 59)), DateTime(2026, 10, 12));
      expect(weekStartOf(DateTime(2026, 10, 19)), DateTime(2026, 10, 19)); // 下周一。
    });

    test('周范围标签：M月D日—M月D日（跨月也对）', () {
      expect(formatWeekRange(DateTime(2026, 10, 12)), '10月12日—10月18日');
      expect(formatWeekRange(DateTime(2026, 10, 26)), '10月26日—11月1日');
    });
  });
}
