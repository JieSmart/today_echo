/// 每周总结仓储测试：保存、覆盖、按周查询与监听（与日总结独立互不影响）。
library;

import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  group('DriftWeeklySummaryRepository', () {
    late EchoDatabase db;
    late DriftWeeklySummaryRepository repo;

    setUp(() {
      db = openTestDb();
      repo = DriftWeeklySummaryRepository(db);
    });
    tearDown(() => db.close());

    WeeklySummary makeWeekly(DateTime weekStart) => WeeklySummary(
      weekStart: weekStart,
      markdown: '# 本周回响',
      createdAt: DateTime(2026, 10, 18, 20),
      model: 'glm-4.7',
      localPath: '/s/weekly-2026-10-12.md',
    );

    test('未保存时返回 null', () async {
      expect(await repo.byWeekStart(DateTime(2026, 10, 12)), isNull);
    });

    test('保存后按周一起查询（日期键归一化，同周内任一天查都命中）', () async {
      await repo.save(makeWeekly(DateTime(2026, 10, 12))); // 周一。

      // 用该周周三查询也应命中（调用方传周一，这里验证键归一化本身）。
      final back = await repo.byWeekStart(DateTime(2026, 10, 14, 9, 30));
      expect(back!.markdown, '# 本周回响');
      expect(back.model, 'glm-4.7');
      expect(back.localPath, '/s/weekly-2026-10-12.md');
      expect(back.createdAt, DateTime(2026, 10, 18, 20));
    });

    test('同周再次保存覆盖', () async {
      await repo.save(makeWeekly(DateTime(2026, 10, 12)));
      await repo.save(
        WeeklySummary(
          weekStart: DateTime(2026, 10, 12),
          markdown: '# 修订版',
          createdAt: DateTime(2026, 10, 18, 21),
          model: 'glm-4.7',
          feishuUrl: 'https://feishu.cn/doc/w1',
        ),
      );

      final back = await repo.byWeekStart(DateTime(2026, 10, 12));
      expect(back!.markdown, '# 修订版');
      expect(back.feishuUrl, 'https://feishu.cn/doc/w1');
      expect(back.localPath, isNull);
    });

    test('不同周互不覆盖', () async {
      await repo.save(makeWeekly(DateTime(2026, 10, 12)));
      await repo.save(
        WeeklySummary(
          weekStart: DateTime(2026, 10, 19),
          markdown: '# 下一周',
          createdAt: DateTime(2026, 10, 25, 20),
        ),
      );

      expect((await repo.byWeekStart(DateTime(2026, 10, 12)))!.markdown, '# 本周回响');
      expect((await repo.byWeekStart(DateTime(2026, 10, 19)))!.markdown, '# 下一周');
    });

    test('与每日总结（summaries 表）互不影响', () async {
      final daily = DriftSummaryRepository(db);
      await daily.save(
        DailySummary(
          day: DateTime(2026, 10, 12),
          markdown: '# 今日回响',
          createdAt: DateTime(2026, 10, 12, 22),
        ),
      );
      await repo.save(makeWeekly(DateTime(2026, 10, 12)));

      expect((await daily.byDay(DateTime(2026, 10, 12)))!.markdown, '# 今日回响');
      expect((await repo.byWeekStart(DateTime(2026, 10, 12)))!.markdown, '# 本周回响');
    });

    test('watchWeekStart 发出 null -> 值', () async {
      final weekStart = DateTime(2026, 10, 12);
      final emitted = <WeeklySummary?>[];
      final sub = repo.watchWeekStart(weekStart).listen(emitted.add);
      await pumpEventQueue();
      expect(emitted.single, isNull);

      await repo.save(makeWeekly(weekStart));
      await pumpEventQueue();
      await sub.cancel();

      expect(emitted.last!.markdown, '# 本周回响');
    });
  });
}
