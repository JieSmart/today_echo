/// 文字稿仓储测试：覆盖保存、检索（LIKE 回退 / FTS trigram / 特殊字符）。
library;

import 'package:drift/drift.dart' show OrderingTerm;
import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  late EchoDatabase db;
  late DriftRecordingRepository recordings;
  late DriftTranscriptRepository repo;

  setUp(() {
    db = openTestDb();
    recordings = DriftRecordingRepository(db);
    repo = DriftTranscriptRepository(db);
  });
  tearDown(() => db.close());

  Future<void> seed() async {
    // 两条录音：r1 在 09:00，r2 在 10:00（检索倒序时 r2 应在前）。
    await recordings.upsert(makeRecording('r1', DateTime(2026, 10, 12, 9)));
    await recordings.upsert(makeRecording('r2', DateTime(2026, 10, 12, 10)));
    await repo.save(
      const Transcript(
        recordingId: 'r1',
        utterances: [
          Utterance(start: Duration.zero, end: Duration(seconds: 2), text: '今天开会讨论了 Flutter 项目'),
          Utterance(start: Duration(seconds: 2), end: Duration(seconds: 4), text: '下午去星巴克'),
        ],
      ),
    );
    await repo.save(
      const Transcript(
        recordingId: 'r2',
        utterances: [
          Utterance(start: Duration.zero, end: Duration(seconds: 3), text: '晚饭吃火锅'),
          Utterance(start: Duration(seconds: 3), end: Duration(seconds: 5), text: '50% 的折扣_off'),
        ],
      ),
    );
  }

  Utterance utteranceOf(TranscriptHit hit) => hit.utterance;

  test('byRecording 按 idx 升序返回；无文字稿返回 null', () async {
    await seed();

    final t = await repo.byRecording('r1');
    expect(t!.utterances.map((u) => u.text).toList(), ['今天开会讨论了 Flutter 项目', '下午去星巴克']);
    expect(t.utterances[0].speaker, isNull);

    expect(await repo.byRecording('r9'), isNull);
  });

  test('save 覆盖旧文字稿（事务内删旧插新）', () async {
    await seed();
    await repo.save(
      const Transcript(
        recordingId: 'r1',
        utterances: [Utterance(start: Duration.zero, end: Duration(seconds: 1), text: '全新内容')],
      ),
    );

    final t = await repo.byRecording('r1');
    expect(t!.utterances.length, 1);
    expect(t.utterances.single.text, '全新内容');
  });

  test('save 空文字稿清空旧内容', () async {
    await seed();
    await repo.save(const Transcript(recordingId: 'r1', utterances: []));
    expect(await repo.byRecording('r1'), isNull);
  });

  test('save 中途失败时事务回滚，旧文字稿不丢（FK 违反触发）', () async {
    await seed();
    final old = await repo.byRecording('r1');
    expect(old, isNotNull); // 前置：r1 有 2 句旧文字稿

    // recordingId 指向不存在的录音：事务内删除成功后 batch 插入因外键失败。
    // 若无事务保护，已删除的旧文字稿无法恢复（数据丢失）。
    await expectLater(
      repo.save(
        const Transcript(
          recordingId: 'nonexistent',
          utterances: [Utterance(start: Duration.zero, end: Duration(seconds: 1), text: '孤儿')],
        ),
      ),
      throwsA(anything),
    );

    // r1 的旧文字稿原样保留。
    final after = await repo.byRecording('r1');
    expect(after!.utterances.map((u) => u.text).toList(), ['今天开会讨论了 Flutter 项目', '下午去星巴克']);
    // 失败的保存没有留下任何句子。
    expect(await repo.byRecording('nonexistent'), isNull);
    // FTS 索引与内容表一致：旧句子仍可检索。
    expect((await repo.search('星巴克')).map((h) => h.recordingId).toList(), ['r1']);
  });

  test('说话人信息往返', () async {
    await recordings.upsert(makeRecording('r1', DateTime(2026)));
    await repo.save(
      const Transcript(
        recordingId: 'r1',
        utterances: [
          Utterance(start: Duration.zero, end: Duration(seconds: 1), text: '你好', speaker: 0),
        ],
      ),
    );
    expect((await repo.byRecording('r1'))!.utterances.single.speaker, 0);
  });

  test('读取时把非连续簇 id 重排为 1..K（2026-10-19 走查 F5：旧数据治疗）', () async {
    await recordings.upsert(makeRecording('r2', DateTime(2026)));
    await repo.save(
      const Transcript(
        recordingId: 'r2',
        utterances: [
          Utterance(
            start: Duration(seconds: 10),
            end: Duration(seconds: 12),
            text: '乙',
            speaker: 11,
          ),
          Utterance(start: Duration.zero, end: Duration(seconds: 5), text: '甲', speaker: 38),
          Utterance(start: Duration(seconds: 5), end: Duration(seconds: 9), text: '丙'),
          Utterance(
            start: Duration(seconds: 12),
            end: Duration(seconds: 14),
            text: '丁',
            speaker: 38,
          ),
        ],
      ),
    );
    final loaded = (await repo.byRecording('r2'))!.utterances;
    // idx 序首现定号：11→1、38→2；null 不占编号；库里的原始值不改。
    expect(loaded.map((u) => [u.text, u.speaker]).toList(), const [
      ['乙', 1],
      ['甲', 2],
      ['丙', null],
      ['丁', 2],
    ]);
    final raw =
        await (db.select(db.utterances)
              ..where((t) => t.recordingId.equals('r2'))
              ..orderBy([(t) => OrderingTerm.asc(t.idx)]))
            .get();
    expect(raw.map((r) => r.speaker).toList(), [11, 38, null, 38]);
  });

  group('search', () {
    test('中文 1 字 / 2 字查询走 LIKE 回退', () async {
      await seed();

      final one = await repo.search('火');
      expect(one.map(utteranceOf).map((u) => u.text), ['晚饭吃火锅']);

      final two = await repo.search('讨论');
      expect(two.single.recordingId, 'r1');
      expect(two.single.utterance.text, '今天开会讨论了 Flutter 项目');
    });

    test('3 字以上中文查询走 FTS MATCH', () async {
      await seed();

      final hits = await repo.search('星巴克');
      expect(hits.single.recordingId, 'r1');
      expect(hits.single.utterance.text, '下午去星巴克');
    });

    test('英文查询不区分大小写', () async {
      await seed();

      final hits = await repo.search('flutter');
      expect(hits.single.utterance.text, contains('Flutter'));
    });

    test('结果按录音开始时间倒序', () async {
      await seed();
      // r1、r2 都包含命中词，r2 开始时间更晚，应排在前面。
      await repo.save(
        const Transcript(
          recordingId: 'r2',
          utterances: [
            Utterance(start: Duration.zero, end: Duration(seconds: 1), text: '散会后又去了星巴克'),
          ],
        ),
      );

      final hits = await repo.search('星巴克');
      expect(hits.map((h) => h.recordingId).toList(), ['r2', 'r1']);
    });

    test('特殊字符 % _ " * 不报错且按字面量匹配', () async {
      await seed();

      // LIKE 回退路径（1~2 字）：转义后的 % _ 只按字面量匹配，
      // 若未转义它们会命中全部 4 句，因此断言只命中含该字符的一句。
      expect((await repo.search('%')).length, 1);
      expect((await repo.search('_')).length, 1);
      expect(await repo.search('%'), isNotEmpty);
      expect(await repo.search('_'), isNotEmpty);
      expect(await repo.search('50'), isNotEmpty); // LIKE 任意两字
      // FTS 路径（>= 3 字），引号与通配符按字面量处理，不报错。
      expect(await repo.search('折扣_off'), isNotEmpty);
      expect(await repo.search('a"b*c'), isEmpty);
      expect(await repo.search('50%_x'), isEmpty); // 无此连续子串
    });

    test('limit 限制返回条数', () async {
      await seed();
      final hits = await repo.search('下', limit: 1);
      expect(hits.length, 1);
    });

    test('limit/offset 分页：窗口按检索顺序推进，越界返回空', () async {
      await seed();
      // 另播三条片段，各含两句「复盘」（LIKE 回退路径），共 6 条命中；
      // 检索顺序按片段开始时间倒序、片段内 idx 倒序：r5 → r4 → r3。
      for (final (id, hour) in [('r3', 11), ('r4', 12), ('r5', 13)]) {
        await recordings.upsert(makeRecording(id, DateTime(2026, 10, 12, hour)));
        await repo.save(
          Transcript(
            recordingId: id,
            utterances: [
              Utterance(start: Duration.zero, end: const Duration(seconds: 1), text: '第一句复盘记录'),
              const Utterance(
                start: Duration(seconds: 1),
                end: Duration(seconds: 2),
                text: '第二句复盘记录',
              ),
            ],
          ),
        );
      }

      final all = await repo.search('复盘');
      expect(all.length, 6);

      // 分页窗口拼接后与全量顺序一致。
      final page1 = await repo.search('复盘', limit: 4, offset: 0);
      final page2 = await repo.search('复盘', limit: 4, offset: 4);
      expect(page1.length, 4);
      expect(page2.length, 2);
      expect(
        [...page1, ...page2].map((h) => h.recordingId).toList(),
        all.map((h) => h.recordingId).toList(),
      );
      expect(
        [...page1, ...page2].map(utteranceOf).map((u) => u.text).toList(),
        all.map(utteranceOf).map((u) => u.text).toList(),
      );

      // offset 超过总命中数返回空；负 offset 同样不产生非法 SQL。
      expect(await repo.search('复盘', limit: 4, offset: 6), isEmpty);
      expect(await repo.search('复盘', limit: 4, offset: -1), isEmpty);
    });

    test('最近删除的片段默认不参与检索，includeTrashed 可包含', () async {
      await seed();
      // r2 进入「最近删除」（trashedAt 落库）。
      final r2 = await recordings.byId('r2');
      await recordings.upsert(
        Recording(
          id: r2!.id,
          startedAt: r2.startedAt,
          duration: r2.duration,
          rawPath: r2.rawPath,
          status: r2.status,
          triage: TriageStatus.rejected,
          trashedAt: DateTime(2026, 10, 13),
        ),
      );

      // 默认不含：只剩 r1 的命中。
      expect(await repo.search('火锅'), isEmpty);
      expect((await repo.search('星巴克')).map((h) => h.recordingId).toList(), ['r1']);

      // includeTrashed: true 时最近删除也能搜到。
      expect((await repo.search('火锅', includeTrashed: true)).map((h) => h.recordingId).toList(), [
        'r2',
      ]);
      expect((await repo.search('星巴克', includeTrashed: true)).length, 1);
    });

    test('空查询返回空列表', () async {
      expect(await repo.search(''), isEmpty);
      expect(await repo.search('   '), isEmpty);
    });

    test('limit <= 0 返回空列表，不产生非法 SQL', () async {
      await seed();
      expect(await repo.search('开会', limit: 0), isEmpty);
      expect(await repo.search('开会', limit: -5), isEmpty);
    });
  });
}
