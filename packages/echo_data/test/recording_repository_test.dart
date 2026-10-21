/// 录音仓储测试：增删改查、按天边界、pending 过滤与排序、月级日历聚合、watch 监听。
library;

import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  late EchoDatabase db;
  late DriftRecordingRepository repo;

  setUp(() {
    db = openTestDb();
    repo = DriftRecordingRepository(db);
  });
  tearDown(() => db.close());

  test('upsert 与 byId 往返', () async {
    final r = makeRecording(
      '20261012-090000-000',
      DateTime(2026, 10, 12, 9),
      status: ProcessingStatus.failed,
      error: 'boom',
      denoisedPath: '/tmp/d.wav',
    );
    await repo.upsert(r);

    final back = await repo.byId('20261012-090000-000');
    expect(back, r);

    expect(await repo.byId('nope'), isNull);
  });

  test('upsert 同 id 覆盖旧记录', () async {
    final r = makeRecording('r1', DateTime(2026, 10, 12, 9));
    await repo.upsert(r);
    await repo.upsert(r.copyWith(status: ProcessingStatus.completed, denoisedPath: '/d.wav'));

    final back = await repo.byId('r1');
    expect(back!.status, ProcessingStatus.completed);
    expect(back.denoisedPath, '/d.wav');
  });

  test('upsert 覆盖时 nullable 字段按新值为 null 落库（整行替换语义）', () async {
    // failed + error 非空 + 降噪路径非空 → completed 全清：error/denoisedPath 应回到 null。
    await repo.upsert(
      makeRecording(
        'r1',
        DateTime(2026, 10, 12, 9),
        status: ProcessingStatus.failed,
        error: 'boom',
        denoisedPath: '/tmp/old.wav',
      ),
    );
    await repo.upsert(
      makeRecording('r1', DateTime(2026, 10, 12, 9), status: ProcessingStatus.completed),
    );

    final back = await repo.byId('r1');
    expect(back!.status, ProcessingStatus.completed);
    expect(back.error, isNull, reason: '覆盖后 error 应清空');
    expect(back.denoisedPath, isNull, reason: '覆盖后 denoisedPath 应清空');
  });

  test('delete 级联删除 rejected 片段的文字稿（彻底清出最近删除不留孤儿句）', () async {
    final transcripts = DriftTranscriptRepository(db);
    final trashed = Recording(
      id: 'trash1',
      startedAt: DateTime(2026, 10, 12, 9),
      duration: const Duration(minutes: 1),
      rawPath: '/tmp/trash1.raw.wav',
      status: ProcessingStatus.completed,
      triage: TriageStatus.rejected,
      trashedAt: DateTime(2026, 10, 1),
      trashRetentionDays: 7,
    );
    await repo.upsert(trashed);
    await transcripts.save(
      const Transcript(
        recordingId: 'trash1',
        utterances: [Utterance(start: Duration.zero, end: Duration(seconds: 1), text: '不是正事')],
      ),
    );
    expect(await transcripts.byRecording('trash1'), isNotNull);

    await repo.delete('trash1');
    expect(await repo.byId('trash1'), isNull);
    expect(await transcripts.byRecording('trash1'), isNull, reason: 'rejected 片段删除后句子应级联清掉');
  });

  test('byDay 返回本地当天片段，升序，午夜边界正确', () async {
    final day = DateTime(2026, 10, 12);
    await repo.upsert(makeRecording('a', DateTime(2026, 10, 12, 23, 59, 59, 999)));
    await repo.upsert(makeRecording('b', DateTime(2026, 10, 12)));
    await repo.upsert(makeRecording('c', DateTime(2026, 10, 12, 8)));
    // 边界外：前一天最后一毫秒、次日第一毫秒。
    await repo.upsert(makeRecording('prev', DateTime(2026, 10, 11, 23, 59, 59, 999)));
    await repo.upsert(makeRecording('next', DateTime(2026, 10, 13)));

    final rows = await repo.byDay(day);
    expect(rows.map((r) => r.id).toList(), ['b', 'c', 'a']);
  });

  test('pending 只返回 recorded/denoised/failed 且按开始时间升序', () async {
    final day = DateTime(2026, 10, 12);
    await repo.upsert(
      makeRecording('a', day.add(const Duration(hours: 3)), status: ProcessingStatus.completed),
    );
    await repo.upsert(
      makeRecording(
        'b',
        day.add(const Duration(hours: 1)),
        status: ProcessingStatus.failed,
        error: 'x',
      ),
    );
    await repo.upsert(
      makeRecording('c', day.add(const Duration(hours: 2)), status: ProcessingStatus.denoised),
    );
    await repo.upsert(makeRecording('d', day.add(const Duration(hours: 4))));

    final rows = await repo.pending();
    expect(rows.map((r) => r.id).toList(), ['b', 'c', 'd']);
  });

  test('recordedDaysOfMonth：只算当月、同日去重、最近删除也算、空月为空', () async {
    // 当月三天（其中 10 号两段 → 去重成一个日期）。
    await repo.upsert(makeRecording('a', DateTime(2026, 10, 10, 9)));
    await repo.upsert(makeRecording('b', DateTime(2026, 10, 10, 22)));
    await repo.upsert(makeRecording('c', DateTime(2026, 10, 31, 23, 59, 59, 999)));
    // 最近删除的片段也算「这一天录过」。
    await repo.upsert(
      Recording(
        id: 'trashed',
        startedAt: DateTime(2026, 10, 12, 8),
        duration: const Duration(minutes: 1),
        rawPath: '/tmp/trashed.raw.wav',
        status: ProcessingStatus.completed,
        triage: TriageStatus.rejected,
        trashedAt: DateTime(2026, 10, 20),
      ),
    );
    // 边界外：上月末最后一毫秒、下月第一毫秒。
    await repo.upsert(makeRecording('prev', DateTime(2026, 9, 30, 23, 59, 59, 999)));
    await repo.upsert(makeRecording('next', DateTime(2026, 11, 1)));

    final days = await repo.recordedDaysOfMonth(2026, 10);
    expect(days, {DateTime(2026, 10, 10), DateTime(2026, 10, 12), DateTime(2026, 10, 31)});

    // 空月返回空集合；跨年（12 月 → 次年 1 月）由 DateTime(year, month+1) 归一。
    expect(await repo.recordedDaysOfMonth(2026, 8), isEmpty);
    expect(await repo.recordedDaysOfMonth(2027, 1), isEmpty);
  });

  test('watchDay 发出初始值并在写入后更新', () async {
    final day = DateTime(2026, 10, 12);
    final emitted = <List<Recording>>[];
    final sub = repo.watchDay(day).listen(emitted.add);
    await pumpEventQueue();

    await repo.upsert(makeRecording('a', day.add(const Duration(hours: 1))));
    await pumpEventQueue();
    await repo.upsert(makeRecording('b', day.add(const Duration(hours: 2))));
    await pumpEventQueue();
    // 不属于当天的写入不触发有效变化（行集不变也可能重发相同快照）。
    await sub.cancel();

    expect(emitted.first, isEmpty);
    expect(emitted.last.map((r) => r.id), containsAll(['a', 'b']));
    expect(emitted.last.length, 2);
  });

  test('delete 删除指定录音', () async {
    await repo.upsert(makeRecording('a', DateTime(2026)));
    await repo.upsert(makeRecording('b', DateTime(2026)));
    await repo.delete('a');

    expect(await repo.byId('a'), isNull);
    expect(await repo.byId('b'), isNotNull);
  });
}
