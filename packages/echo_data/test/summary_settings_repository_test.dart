/// 总结与设置仓储测试：保存、覆盖、监听与默认值。
library;

import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  group('DriftSummaryRepository', () {
    late EchoDatabase db;
    late DriftSummaryRepository repo;

    setUp(() {
      db = openTestDb();
      repo = DriftSummaryRepository(db);
    });
    tearDown(() => db.close());

    DailySummary makeSummary(DateTime day) => DailySummary(
      day: day,
      markdown: '# 总结',
      createdAt: DateTime(2026, 10, 12, 22),
      model: 'glm-4.7',
      localPath: '/s/2026-10-12.md',
    );

    test('未保存时返回 null', () async {
      expect(await repo.byDay(DateTime(2026, 10, 12)), isNull);
    });

    test('保存后按天查询（日期键归一化）', () async {
      await repo.save(makeSummary(DateTime(2026, 10, 12, 9, 30)));

      // 用同一天不同时刻查询也应命中。
      final back = await repo.byDay(DateTime(2026, 10, 12, 23, 59));
      expect(back!.markdown, '# 总结');
      expect(back.model, 'glm-4.7');
      expect(back.localPath, '/s/2026-10-12.md');
      expect(back.day, DateTime(2026, 10, 12));
      expect(back.createdAt, DateTime(2026, 10, 12, 22));
    });

    test('同一天再次保存覆盖', () async {
      await repo.save(makeSummary(DateTime(2026, 10, 12)));
      await repo.save(
        DailySummary(
          day: DateTime(2026, 10, 12),
          markdown: '# 修订版',
          createdAt: DateTime(2026, 10, 12, 23),
          model: 'glm-4.7',
          feishuUrl: 'https://feishu.cn/doc/x',
        ),
      );

      final back = await repo.byDay(DateTime(2026, 10, 12));
      expect(back!.markdown, '# 修订版');
      expect(back.feishuUrl, 'https://feishu.cn/doc/x');
      expect(back.localPath, isNull);
    });

    test('watchDay 发出 null -> 值', () async {
      final day = DateTime(2026, 10, 12);
      final emitted = <DailySummary?>[];
      final sub = repo.watchDay(day).listen(emitted.add);
      await pumpEventQueue();
      expect(emitted.single, isNull);

      await repo.save(makeSummary(day));
      await pumpEventQueue();
      await sub.cancel();

      expect(emitted.last!.markdown, '# 总结');
    });

    test('all 返回全部天（day 从日期键反解）', () async {
      expect(await repo.all(), isEmpty);
      await repo.save(makeSummary(DateTime(2026, 10, 11)));
      await repo.save(makeSummary(DateTime(2026, 10, 12)));

      final all = await repo.all();
      expect(all.length, 2);
      expect(all.map((s) => s.day).toSet(), {DateTime(2026, 10, 11), DateTime(2026, 10, 12)});
      expect(all.every((s) => s.markdown == '# 总结'), isTrue);
      expect(all.every((s) => s.localPath == '/s/2026-10-12.md'), isTrue);
    });
  });

  group('DriftSettingsRepository', () {
    late EchoDatabase db;
    late DriftSettingsRepository repo;

    setUp(() {
      db = openTestDb();
      repo = DriftSettingsRepository(db);
    });
    tearDown(() => db.close());

    test('未保存时返回默认设置', () async {
      final s = await repo.load();
      expect(s.silenceTimeoutMinutes, 3);
      expect(s.summaryHour, 22);
      expect(s.glossary, isEmpty);
    });

    test('save 后 load 往返一致', () async {
      const s = AppSettings(
        silenceTimeoutMinutes: 3,
        summaryHour: 21,
        summaryMinute: 30,
        glossary: ['GLM', 'sherpa-onnx'],
        feishuEnabled: true,
        minFreeSpaceMb: 1024,
      );
      await repo.save(s);

      final back = await repo.load();
      expect(back.toJson(), s.toJson());
    });

    test('watch 发出默认值并在保存后更新', () async {
      final emitted = <AppSettings>[];
      final sub = repo.watch().listen(emitted.add);
      await pumpEventQueue();
      expect(emitted.single.silenceTimeoutMinutes, 3);

      await repo.save(const AppSettings(silenceTimeoutMinutes: 2));
      await pumpEventQueue();
      await sub.cancel();

      expect(emitted.last.silenceTimeoutMinutes, 2);
    });
  });
}
