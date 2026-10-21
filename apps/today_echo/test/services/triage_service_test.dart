/// 三分类装配层测试：
/// - RecordingTriageActions：五个动作的状态迁移（含 trashedAt / trashRetentionDays
///   的写入与清除）与 deleteNow 删文件；
/// - SegmentTriageRunner：三种 verdict 写回、未定论/异常落 pending + 失败附注
///   （N 累计）、只判「completed 且未定论」的片段；
/// - TrashPurgeRunner：只清到期片段（数据库 + 音频文件）。
library;

import 'dart:async';
import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:echo_summary/echo_summary.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:today_echo/services/retention_runner.dart';
import 'package:today_echo/services/triage_service.dart';
import 'package:today_echo/ui/demo/demo.dart';

/// 造一段基础片段。
Recording baseRecording(
  String id, {
  TriageStatus triage = TriageStatus.pending,
  ProcessingStatus status = ProcessingStatus.completed,
  String? title,
  String? triageNote,
  DateTime? trashedAt,
  int? trashRetentionDays,
  String? rawPath,
  String? denoisedPath,
}) => Recording(
  id: id,
  startedAt: DateTime(2026, 1, 10, 9, 21, 18),
  duration: const Duration(minutes: 2),
  status: status,
  rawPath: rawPath ?? '/demo/$id.wav',
  denoisedPath: denoisedPath,
  triage: triage,
  triageNote: triageNote,
  trashedAt: trashedAt,
  trashRetentionDays: trashRetentionDays,
  title: title,
);

void main() {
  group('RecordingTriageActions', () {
    late DemoRecordingRepository repo;
    late RecordingTriageActions actions;

    setUp(() {
      repo = DemoRecordingRepository();
      actions = RecordingTriageActions(recordings: repo, trashDays: () => 45);
    });

    test('confirm：待确认 → 已确认，清附注与最近删除字段', () async {
      repo.put(
        baseRecording(
          'a',
          triageNote: '第 1 次请求失败',
          trashedAt: DateTime(2026, 1, 1),
          trashRetentionDays: 30,
        ),
      );
      await actions.confirm('a');
      final r = (await repo.byId('a'))!;
      expect(r.triage, TriageStatus.confirmed);
      expect(r.triageNote, isNull);
      expect(r.trashedAt, isNull);
      expect(r.trashRetentionDays, isNull);
    });

    test('reject：→ 最近删除，写 trashedAt 与注入的保留天数', () async {
      repo.put(baseRecording('a'));
      await actions.reject('a');
      final r = (await repo.byId('a'))!;
      expect(r.triage, TriageStatus.rejected);
      expect(r.trashedAt, isNotNull);
      expect(r.trashRetentionDays, 45);
    });

    test('未注入 trashDays 时默认 30 天', () async {
      final defaults = RecordingTriageActions(recordings: repo);
      repo.put(baseRecording('a'));
      await defaults.reject('a');
      expect((await repo.byId('a'))!.trashRetentionDays, defaultTrashRetentionDays);
    });

    test('unconfirm：已确认 → 待确认', () async {
      repo.put(baseRecording('a', triage: TriageStatus.confirmed, title: '晨会对齐'));
      await actions.unconfirm('a');
      final r = (await repo.byId('a'))!;
      expect(r.triage, TriageStatus.pending);
      expect(r.title, '晨会对齐');
    });

    test('recover：最近删除 → 待确认，清 trashedAt / trashRetentionDays，保留标题', () async {
      repo.put(
        baseRecording(
          'a',
          triage: TriageStatus.rejected,
          title: '茶水间闲聊',
          trashedAt: DateTime(2026, 1, 1),
          trashRetentionDays: 30,
        ),
      );
      await actions.recover('a');
      final r = (await repo.byId('a'))!;
      expect(r.triage, TriageStatus.pending);
      expect(r.trashedAt, isNull);
      expect(r.trashRetentionDays, isNull);
      expect(r.title, '茶水间闲聊');
    });

    test('deleteNow：删数据库记录 + raw / denoised 文件；文件缺失不报错', () async {
      final tmp = await Directory.systemTemp.createTemp('triage_test');
      addTearDown(() => tmp.delete(recursive: true));
      final raw = File(p.join(tmp.path, 'a.wav'));
      final denoised = File(p.join(tmp.path, 'a.denoised.wav'));
      await raw.writeAsBytes([1, 2, 3]);
      await denoised.writeAsBytes([4, 5]);

      repo.put(
        baseRecording(
          'a',
          triage: TriageStatus.rejected,
          rawPath: raw.path,
          denoisedPath: denoised.path,
        ),
      );
      await actions.deleteNow('a');

      expect(await repo.byId('a'), isNull);
      expect(await raw.exists(), isFalse);
      expect(await denoised.exists(), isFalse);

      // 不存在的 id：不抛错。
      await actions.deleteNow('missing');
    });
  });

  group('SegmentTriageRunner', () {
    late DemoRecordingRepository repo;
    late DemoTranscriptRepository transcripts;
    late List<List<String>> judgedLines;

    /// 按脚本依次返回的判定结果；thrown 非 null 时判定抛异常。
    final script = <TriageDecision>[];
    Object? thrown;

    void seedCompleted(String id, {TriageStatus triage = TriageStatus.processing}) {
      repo.put(baseRecording(id, triage: triage));
      transcripts.put(
        Transcript(
          recordingId: id,
          utterances: const [
            Utterance(start: Duration.zero, end: Duration(seconds: 5), speaker: 1, text: '先过一下排期。'),
            Utterance(
              start: Duration(seconds: 5),
              end: Duration(seconds: 10),
              speaker: 2,
              text: '好，周三提测。',
            ),
          ],
        ),
      );
    }

    SegmentTriageRunner buildRunner({int Function()? trashDays}) => SegmentTriageRunner(
      recordings: repo,
      transcripts: transcripts,
      judge: ({required lines, glossary = const []}) async {
        judgedLines.add(List.of(lines));
        final error = thrown;
        if (error != null) {
          throw error;
        }
        return script.removeAt(0);
      },
      trashDays: trashDays,
    );

    setUp(() {
      repo = DemoRecordingRepository();
      transcripts = DemoTranscriptRepository();
      judgedLines = [];
      script.clear();
      thrown = null;
    });

    test('yes → confirmed + 标题', () async {
      seedCompleted('a');
      script.add(const TriageDecision(verdict: TriageVerdict.yes, title: '晨会对齐 · 排期'));
      await buildRunner().process('a');
      final r = (await repo.byId('a'))!;
      expect(r.triage, TriageStatus.confirmed);
      expect(r.title, '晨会对齐 · 排期');
      expect(r.triageNote, isNull);
    });

    test('maybe → pending + 标题，无附注', () async {
      seedCompleted('a');
      script.add(const TriageDecision(verdict: TriageVerdict.maybe, title: '疑似 · 需求讨论'));
      await buildRunner().process('a');
      final r = (await repo.byId('a'))!;
      expect(r.triage, TriageStatus.pending);
      expect(r.title, '疑似 · 需求讨论');
      expect(r.triageNote, isNull);
    });

    test('no → rejected + trashedAt + 注入的保留天数', () async {
      seedCompleted('a');
      script.add(const TriageDecision(verdict: TriageVerdict.no, title: '茶水间闲聊'));
      await buildRunner(trashDays: () => 45).process('a');
      final r = (await repo.byId('a'))!;
      expect(r.triage, TriageStatus.rejected);
      expect(r.trashedAt, isNotNull);
      expect(r.trashRetentionDays, 45);
      expect(r.title, '茶水间闲聊');
    });

    test('未定论（解析失败）→ pending + 第 1 次失败附注', () async {
      seedCompleted('a');
      script.add(TriageDecision.undecided);
      await buildRunner().process('a');
      final r = (await repo.byId('a'))!;
      expect(r.triage, TriageStatus.pending);
      expect(r.triageNote, contains('第 1 次'));
      expect(r.triageNote, contains('「疑似」暂存'));
    });

    test('SummaryException → pending + 附注，且不外抛；再次失败 N 累计', () async {
      seedCompleted('a');
      thrown = const SummaryException('网络超时');
      await buildRunner().process('a');
      var r = (await repo.byId('a'))!;
      expect(r.triage, TriageStatus.pending);
      expect(r.triageNote, contains('第 1 次'));

      // 跨重启等价：附注里的计数被解析后 +1。
      thrown = const SummaryException('仍超时');
      await buildRunner().process('a');
      r = (await repo.byId('a'))!;
      expect(r.triageNote, contains('第 2 次'));
    });

    test('组行格式与每日总结一致：[HH:mm:ss] 说话人 N：文本', () async {
      seedCompleted('a');
      script.add(const TriageDecision(verdict: TriageVerdict.yes));
      await buildRunner().process('a');
      expect(judgedLines, hasLength(1));
      expect(judgedLines.single.first, '[09:21:18] 说话人 1：先过一下排期。');
      expect(judgedLines.single[1], '[09:21:23] 说话人 2：好，周三提测。');
    });

    test('无文字稿 → pending + 人工确认附注，不调用判定器', () async {
      repo.put(baseRecording('a', triage: TriageStatus.processing));
      await buildRunner().process('a');
      final r = (await repo.byId('a'))!;
      expect(r.triage, TriageStatus.pending);
      expect(r.triageNote, contains('人工确认'));
      expect(judgedLines, isEmpty);
    });

    test('已有归置结论的片段不重复判定（保护用户手改）', () async {
      seedCompleted('a', triage: TriageStatus.confirmed);
      await buildRunner().process('a');
      expect(judgedLines, isEmpty);
      expect((await repo.byId('a'))!.triage, TriageStatus.confirmed);
    });

    test('processCompleted：只判 completed 且 processing 的片段', () async {
      seedCompleted('a'); // 判。
      repo.put(
        baseRecording('b', status: ProcessingStatus.denoised, triage: TriageStatus.processing),
      ); // 链路未完，跳过。
      seedCompleted('c', triage: TriageStatus.confirmed); // 已有结论，跳过。
      script.add(const TriageDecision(verdict: TriageVerdict.yes, title: '晨会'));
      await buildRunner().processCompleted();
      expect(judgedLines, hasLength(1));
      expect((await repo.byId('a'))!.triage, TriageStatus.confirmed);
      expect((await repo.byId('b'))!.triage, TriageStatus.processing);
      expect((await repo.byId('c'))!.triage, TriageStatus.confirmed);
    });

    test('单段失败不阻断 processCompleted 其余片段', () async {
      seedCompleted('a');
      seedCompleted('b');
      thrown = const SummaryException('网络超时');
      var calls = 0;
      // script 为空且 thrown 置空后正常返回：手动构造第二段成功。
      final runner = SegmentTriageRunner(
        recordings: repo,
        transcripts: transcripts,
        judge: ({required lines, glossary = const []}) async {
          calls++;
          if (calls == 1) {
            throw const SummaryException('网络超时');
          }
          return const TriageDecision(verdict: TriageVerdict.yes, title: '晨会');
        },
      );
      await runner.processCompleted();
      expect(calls, 2);
      expect((await repo.byId('a'))!.triage, TriageStatus.pending);
      expect((await repo.byId('b'))!.triage, TriageStatus.confirmed);
      thrown = null;
    });

    test('判定失败达到上限后停止自动重试', () async {
      seedCompleted('a');
      var calls = 0;
      final runner = SegmentTriageRunner(
        recordings: repo,
        transcripts: transcripts,
        judge: ({required lines, glossary = const []}) async {
          calls++;
          throw const SummaryException('API Key 无效');
        },
      );
      // 连续调用 processCompleted（模拟每次启动 / 每段录完 / 插电）：
      // 最多自动请求 maxAutoTriageAttempts 次，之后不再打接口。
      for (var i = 0; i < 6; i++) {
        await runner.processCompleted();
      }
      expect(calls, maxAutoTriageAttempts);
      final parked = await repo.byId('a');
      expect(parked!.triage, TriageStatus.pending);
      expect(parked.triageNote, contains('已暂停自动重试'));
    });
  });

  group('TrashPurgeRunner', () {
    late DemoRecordingRepository repo;
    late Directory tmp;
    late File expiredRaw;
    late File expiredDenoised;

    setUp(() async {
      repo = DemoRecordingRepository();
      tmp = await Directory.systemTemp.createTemp('triage_purge_test');
      addTearDown(() => tmp.delete(recursive: true));
      expiredRaw = File(p.join(tmp.path, 'expired.wav'));
      expiredDenoised = File(p.join(tmp.path, 'expired.denoised.wav'));
      await expiredRaw.writeAsBytes([1]);
      await expiredDenoised.writeAsBytes([2]);
    });

    test('只清到期片段：数据库与音频文件都删；未到期与正常片段不动', () async {
      final now = DateTime.now();
      // 到期：进入最近删除 31 天、保留 30 天 → daysLeft == 0。
      repo.put(
        baseRecording(
          'expired',
          triage: TriageStatus.rejected,
          trashedAt: now.subtract(const Duration(days: 31)),
          trashRetentionDays: 30,
          rawPath: expiredRaw.path,
          denoisedPath: expiredDenoised.path,
        ),
      );
      // 未到期：进入 2 天。
      repo.put(
        baseRecording(
          'fresh',
          triage: TriageStatus.rejected,
          trashedAt: now.subtract(const Duration(days: 2)),
          trashRetentionDays: 30,
        ),
      );
      repo.put(baseRecording('kept', triage: TriageStatus.confirmed));

      await TrashPurgeRunner(recordings: repo).scanAll();

      expect(await repo.byId('expired'), isNull);
      expect(await expiredRaw.exists(), isFalse);
      expect(await expiredDenoised.exists(), isFalse);
      expect(await repo.byId('fresh'), isNotNull);
      expect(await repo.byId('kept'), isNotNull);
    });

    test('没有到期片段时是空操作', () async {
      repo.put(baseRecording('kept', triage: TriageStatus.confirmed));
      await TrashPurgeRunner(recordings: repo).scanAll();
      expect(await repo.byId('kept'), isNotNull);
    });

    test('expiredTrash 查询抛错：上报后整体返回，不外抛', () async {
      final errors = <Object>[];
      final throwingRepo = _ThrowingExpiredTrashRepo();
      await TrashPurgeRunner(recordings: throwingRepo, onError: (e, _) => errors.add(e)).scanAll();
      expect(errors, isNotEmpty);
    });

    test('单个片段删除失败不阻断其余片段（尽力而为）', () async {
      final now = DateTime.now();
      final blocker = _DeleteFailsOnFirstRepo(failOnId: 'first');
      blocker.put(
        baseRecording(
          'first',
          triage: TriageStatus.rejected,
          trashedAt: now.subtract(const Duration(days: 31)),
          trashRetentionDays: 30,
        ),
      );
      blocker.put(
        baseRecording(
          'second',
          triage: TriageStatus.rejected,
          trashedAt: now.subtract(const Duration(days: 40)),
          trashRetentionDays: 30,
        ),
      );
      final errors = <Object>[];
      await TrashPurgeRunner(recordings: blocker, onError: (e, _) => errors.add(e)).scanAll();
      expect(errors, isNotEmpty); // first 的删除失败被观测
      expect(await blocker.byId('first'), isNotNull); // 失败的还在
      expect(await blocker.byId('second'), isNull); // second 仍被清掉
    });
  });

  group('RetentionRunner', () {
    test('runNow：设置加载与清空回收站的异常都吞掉并经 onError 观测，不外抛', () async {
      final errors = <Object>[];
      final runner = RetentionRunner(
        cleaner: RetentionCleaner(recordings: _AllThrowsRepo(), fileDeleter: _ThrowingDeleter()),
        loadSettings: () async => throw StateError('load settings boom'),
        purgeTrash: () async => throw StateError('purge boom'),
        onError: (error, _) => errors.add(error),
      );
      final report = await runner.runNow();
      expect(report, isNull); // clean 失败 → 无报告
      expect(errors, hasLength(2)); // loadSettings 失败（clean 未跑）+ purge 失败
      expect(errors[0].toString(), contains('load settings boom'));
      expect(errors[1].toString(), contains('purge boom'));
    });

    test('start 后 24h 再跑一次，stop 后不再续期（fake_async）', () {
      FakeAsync(initialTime: DateTime(2026, 10, 12, 9)).run((async) {
        var cleanCount = 0;
        final runner = RetentionRunner(
          cleaner: RetentionCleaner(
            recordings: _CountingCleanRepo(() => cleanCount++),
            fileDeleter: _ThrowingDeleter(),
          ),
          loadSettings: () async => const AppSettings(),
        );
        unawaited(runner.start());
        async.flushMicrotasks();
        expect(cleanCount, 1); // 启动立即跑一次
        expect(runner.isScheduled, isTrue);

        async.elapse(const Duration(days: 1));
        expect(cleanCount, 2); // 24 小时后又跑了一次

        runner.stop();
        expect(runner.isScheduled, isFalse);
        async.elapse(const Duration(days: 3));
        expect(cleanCount, 2); // stop 后不再续期
      });
    });
  });
}

/// expiredTrash 永远抛错的仓储（组合包装而非继承）。
final class _ThrowingExpiredTrashRepo implements RecordingRepository {
  final _inner = DemoRecordingRepository();

  @override
  Future<void> upsert(Recording recording) async => _inner.upsert(recording);
  @override
  Future<Recording?> byId(String id) async => _inner.byId(id);
  @override
  Future<List<Recording>> byDay(DateTime day) async => _inner.byDay(day);
  @override
  Future<List<Recording>> pending() async => _inner.pending();
  @override
  Future<List<Recording>> all() async => _inner.all();
  @override
  Future<Set<DateTime>> recordedDaysOfMonth(int year, int month) =>
      _inner.recordedDaysOfMonth(year, month);
  @override
  Future<List<Recording>> byTriage(Set<TriageStatus> statuses) async => _inner.byTriage(statuses);
  @override
  Future<List<Recording>> expiredTrash() async => throw StateError('db locked');
  @override
  Stream<List<Recording>> watchDay(DateTime day) => _inner.watchDay(day);
  @override
  Stream<List<Recording>> watchTriage(Set<TriageStatus> statuses) => _inner.watchTriage(statuses);
  @override
  Future<void> delete(String id) async => _inner.delete(id);
}

/// delete 对指定 id 抛错的仓储（组合包装，模拟删除失败）。
final class _DeleteFailsOnFirstRepo implements RecordingRepository {
  _DeleteFailsOnFirstRepo({required this.failOnId});

  final String failOnId;
  final _inner = DemoRecordingRepository();

  void put(Recording recording) => _inner.put(recording);

  @override
  Future<void> upsert(Recording recording) async => _inner.upsert(recording);
  @override
  Future<Recording?> byId(String id) async => _inner.byId(id);
  @override
  Future<List<Recording>> byDay(DateTime day) async => _inner.byDay(day);
  @override
  Future<List<Recording>> pending() async => _inner.pending();
  @override
  Future<List<Recording>> all() async => _inner.all();
  @override
  Future<Set<DateTime>> recordedDaysOfMonth(int year, int month) =>
      _inner.recordedDaysOfMonth(year, month);
  @override
  Future<List<Recording>> byTriage(Set<TriageStatus> statuses) async => _inner.byTriage(statuses);
  @override
  Future<List<Recording>> expiredTrash() async => _inner.expiredTrash();
  @override
  Stream<List<Recording>> watchDay(DateTime day) => _inner.watchDay(day);
  @override
  Stream<List<Recording>> watchTriage(Set<TriageStatus> statuses) => _inner.watchTriage(statuses);
  @override
  Future<void> delete(String id) async {
    if (id == failOnId) {
      throw StateError('delete failed: $id');
    }
    return _inner.delete(id);
  }
}

/// all() 抛错的仓储：驱动真实 RetentionCleaner.clean 进入异常路径。
final class _AllThrowsRepo implements RecordingRepository {
  @override
  Future<void> upsert(Recording recording) async {}
  @override
  Future<Recording?> byId(String id) async => null;
  @override
  Future<List<Recording>> byDay(DateTime day) async => const [];
  @override
  Future<List<Recording>> pending() async => const [];
  @override
  Future<List<Recording>> all() async => throw StateError('clean boom');
  @override
  Future<Set<DateTime>> recordedDaysOfMonth(int year, int month) async => const {};
  @override
  Future<List<Recording>> byTriage(Set<TriageStatus> statuses) async => const [];
  @override
  Future<List<Recording>> expiredTrash() async => const [];
  @override
  Stream<List<Recording>> watchDay(DateTime day) => const Stream.empty();
  @override
  Stream<List<Recording>> watchTriage(Set<TriageStatus> statuses) => const Stream.empty();
  @override
  Future<void> delete(String id) async {}
}

/// 删除时抛错的 FileDeleter：驱动真实 RetentionCleaner 的 _delete 失败路径。
final class _ThrowingDeleter implements FileDeleter {
  @override
  Future<void> delete(String path) async => throw StateError('delete boom');
}

/// 空仓储 + all() 计数：让真实 RetentionCleaner.clean 什么都不删、不抛错，
/// 并记录 clean 被调用的次数（all() 每次都会被调用一次）。
final class _CountingCleanRepo implements RecordingRepository {
  _CountingCleanRepo(this.onAll);

  final void Function() onAll;

  @override
  Future<void> upsert(Recording recording) async {}
  @override
  Future<Recording?> byId(String id) async => null;
  @override
  Future<List<Recording>> byDay(DateTime day) async => const [];
  @override
  Future<List<Recording>> pending() async => const [];
  @override
  Future<List<Recording>> all() async {
    onAll();
    return const [];
  }

  @override
  Future<Set<DateTime>> recordedDaysOfMonth(int year, int month) async => const {};

  @override
  Future<List<Recording>> byTriage(Set<TriageStatus> statuses) async => const [];
  @override
  Future<List<Recording>> expiredTrash() async => const [];
  @override
  Stream<List<Recording>> watchDay(DateTime day) => const Stream.empty();
  @override
  Stream<List<Recording>> watchTriage(Set<TriageStatus> statuses) => const Stream.empty();
  @override
  Future<void> delete(String id) async {}
}
