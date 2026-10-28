/// 后处理流水线测试：成功路径、降噪失败不阻断、转写失败标记并继续、充电限制、
/// 防重入、进度流，以及 assignSpeakers 的各种时间重叠归属情况。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:test/test.dart';

import 'fakes.dart';

class _Fixture {
  _Fixture() {
    processor = PostProcessor(
      recordings: recordings,
      transcripts: transcripts,
      denoiser: denoiser,
      transcriber: transcriber,
      diarizer: diarizer,
      dataDir: '/data',
      loadSettings: loadSettings,
      powerState: powerState,
    );
  }

  final recordings = MemoryRecordingRepository();
  final transcripts = MemoryTranscriptRepository();
  final denoiser = FakeDenoiser();
  final transcriber = FakeTranscriber(
    utterances: [
      const Utterance(start: Duration.zero, end: Duration(seconds: 1), text: '你好'),
      const Utterance(start: Duration(seconds: 2), end: Duration(seconds: 3), text: '在忙什么'),
    ],
  );
  final diarizer = FakeDiarizer(
    turns: [const SpeakerTurn(start: Duration.zero, end: Duration(seconds: 3), speaker: 1)],
  );
  final powerState = FakePowerState();
  AppSettings settings = const AppSettings();
  late final PostProcessor processor;

  Future<AppSettings> loadSettings() async => settings;

  Future<Recording> addRecording(String id) async {
    final recording = Recording(
      id: id,
      startedAt: testStartedAt,
      duration: const Duration(seconds: 3),
      rawPath: '/raw/$id.wav',
    );
    await recordings.upsert(recording);
    return recording;
  }
}

/// 抛错的设置加载器（模拟 settings 读取失败）。
class _ThrowingSettingsLoader {
  Object error = 'settings db locked';
  Future<AppSettings> load() async => throw error;
}

void main() {
  group('流水线', () {
    test('成功路径：降噪 → 转写 → 归属 → 文字稿 → completed', () async {
      final f = _Fixture();
      await f.addRecording('r1');
      await f.processor.runNow();

      final recording = (await f.recordings.byId('r1'))!;
      expect(recording.status, ProcessingStatus.completed);
      expect(recording.denoisedPath, '/data/denoised/r1.wav');
      expect(recording.error, isNull);
      expect(f.denoiser.calls.single.outputPath, '/data/denoised/r1.wav');
      // 转写与分离都用降噪版（注意降噪）。
      expect(f.transcriber.calls.single, '/data/denoised/r1.wav');
      expect(f.diarizer.calls.single, '/data/denoised/r1.wav');

      final transcript = await f.transcripts.byRecording('r1');
      expect(transcript, isNotNull);
      expect(transcript!.utterances.map((u) => u.speaker), everyElement(1));
      expect(transcript.utterances.map((u) => u.text), ['你好', '在忙什么']);
    });

    test('降噪失败时回退原始版转写，error 记录降噪原因', () async {
      final f = _Fixture();
      f.denoiser.error = 'model missing';
      await f.addRecording('r1');
      await f.processor.runNow();

      final recording = (await f.recordings.byId('r1'))!;
      expect(recording.status, ProcessingStatus.completed);
      expect(recording.denoisedPath, isNull);
      expect(recording.error, contains('降噪失败'));
      expect(recording.error, contains('model missing'));
      // 无降噪版可用 → 转写退回原始版。
      expect(f.transcriber.calls.single, '/raw/r1.wav');
      expect(f.diarizer.calls.single, '/raw/r1.wav');
      expect(await f.transcripts.byRecording('r1'), isNotNull);
    });

    test('转写失败标记 failed 并继续处理下一个片段', () async {
      final f = _Fixture();
      f.transcriber.error = 'asr crashed';
      await f.addRecording('r1');
      await f.addRecording('r2');
      await f.processor.runNow();

      final failed1 = (await f.recordings.byId('r1'))!;
      expect(failed1.status, ProcessingStatus.failed);
      expect(failed1.error, contains('转写失败'));
      // 第一个失败后仍继续处理了第二个。
      final failed2 = (await f.recordings.byId('r2'))!;
      expect(failed2.status, ProcessingStatus.failed);
      expect(f.transcriber.calls, hasLength(2));
    });

    test('转写失败后修复，下一轮 runNow 重试成功', () async {
      final f = _Fixture();
      f.transcriber.error = 'asr crashed';
      await f.addRecording('r1');
      await f.processor.runNow();
      expect((await f.recordings.byId('r1'))!.status, ProcessingStatus.failed);

      f.transcriber.error = null;
      await f.processor.runNow();
      expect((await f.recordings.byId('r1'))!.status, ProcessingStatus.completed);
      // 第一轮已降噪过，第二轮不重复降噪（denoiser 总调用次数不变）。
      expect(f.denoiser.calls, hasLength(1));
    });

    test('processPending 受「仅充电时处理」限制，runNow 不受限', () async {
      final f = _Fixture();
      f.settings = const AppSettings(processOnlyWhenCharging: true);
      f.powerState.charging = false;
      await f.addRecording('r1');

      await f.processor.processPending();
      expect((await f.recordings.byId('r1'))!.status, ProcessingStatus.recorded);
      expect(f.powerState.queryCount, 1);

      f.powerState.charging = true;
      await f.processor.processPending();
      expect((await f.recordings.byId('r1'))!.status, ProcessingStatus.completed);
    });

    test('未开启充电限制时 processPending 直接执行', () async {
      final f = _Fixture();
      f.settings = const AppSettings(processOnlyWhenCharging: false);
      f.powerState.charging = false;
      await f.addRecording('r1');
      await f.processor.processPending();
      expect((await f.recordings.byId('r1'))!.status, ProcessingStatus.completed);
      expect(f.powerState.queryCount, 0);
    });

    test('rawPath 为空（原始音频已被保留策略清理）的片段被跳过，不处理也不标 failed', () async {
      final f = _Fixture();
      await f.recordings.upsert(
        Recording(
          id: 'cleaned',
          startedAt: testStartedAt,
          duration: const Duration(seconds: 3),
          rawPath: '', // 已清理
          status: ProcessingStatus.recorded,
        ),
      );
      await f.addRecording('r2');
      await f.processor.runNow();

      final cleaned = (await f.recordings.byId('cleaned'))!;
      expect(cleaned.status, ProcessingStatus.recorded); // 未被标记 failed
      expect(cleaned.error, isNull);
      expect(f.denoiser.calls, hasLength(1)); // 只处理了 r2
      expect(f.denoiser.calls.single.inputPath, '/raw/r2.wav');
      // 其余片段照常处理。
      expect((await f.recordings.byId('r2'))!.status, ProcessingStatus.completed);
    });

    test('充电状态查询抛错时 fail-open 继续处理（宁可多跑也不漏跑）', () async {
      final f = _Fixture();
      f.settings = const AppSettings(processOnlyWhenCharging: true);
      final processor = PostProcessor(
        recordings: f.recordings,
        transcripts: f.transcripts,
        denoiser: f.denoiser,
        transcriber: f.transcriber,
        diarizer: f.diarizer,
        dataDir: '/data',
        loadSettings: f.loadSettings,
        powerState: _ThrowingPowerState(),
      );
      await f.addRecording('r1');
      await processor.processPending();
      expect((await f.recordings.byId('r1'))!.status, ProcessingStatus.completed);
    });

    test('设置加载抛错时 fail-open 继续处理', () async {
      final f = _Fixture();
      final errors = <Object>[];
      final loader = _ThrowingSettingsLoader();
      final processor = PostProcessor(
        recordings: f.recordings,
        transcripts: f.transcripts,
        denoiser: f.denoiser,
        transcriber: f.transcriber,
        diarizer: f.diarizer,
        dataDir: '/data',
        loadSettings: loader.load,
        powerState: f.powerState,
        onError: (error, _) => errors.add(error),
      );
      await f.addRecording('r1');
      await processor.processPending();
      expect((await f.recordings.byId('r1'))!.status, ProcessingStatus.completed);
      expect(errors, isNotEmpty);
    });

    test('降噪与转写都失败时 error 拼接两段原因', () async {
      final f = _Fixture();
      f.denoiser.error = 'denoise down';
      f.transcriber.error = 'asr down';
      await f.addRecording('r1');
      await f.processor.runNow();

      final failed = (await f.recordings.byId('r1'))!;
      expect(failed.status, ProcessingStatus.failed);
      expect(failed.error, contains('降噪失败'));
      expect(failed.error, contains('转写失败'));
      expect(failed.error, contains('；'));
    });

    test('处理进行中重复触发是空操作（防重入）', () async {
      final f = _Fixture();
      await f.addRecording('r1');
      final gate = Completer<void>();
      final unblockedTranscriber = _GatedTranscriber(gate, f.transcriber);
      final processor = PostProcessor(
        recordings: f.recordings,
        transcripts: f.transcripts,
        denoiser: f.denoiser,
        transcriber: unblockedTranscriber,
        diarizer: f.diarizer,
        dataDir: '/data',
      );

      final first = processor.runNow();
      // 等到第一次转写真正开始。
      await unblockedTranscriber.started.future;
      await processor.runNow(); // 第二次调用应被防重入忽略
      gate.complete();
      await first;

      expect(unblockedTranscriber.calls, hasLength(1));
    });

    test('进度流依次汇报剩余数量与当前片段', () async {
      final f = _Fixture();
      await f.addRecording('r1');
      await f.addRecording('r2');
      final events = <PipelineProgress>[];
      f.processor.progress.listen(events.add);
      await f.processor.runNow();

      expect(events.first.pending, 2);
      expect(events.first.currentRecordingId, 'r1');
      expect(events[1].pending, 1);
      expect(events[1].currentRecordingId, 'r2');
      expect(events.last, PipelineProgress.idle);
    });
  });

  group('重新转写（retranscribe）', () {
    test('成功：覆盖旧文字稿，completed 保持，triage/title 不变且 error 被清', () async {
      final f = _Fixture();
      final recording = await f.addRecording('r1');
      // 预置：已完成 + 已确认正事 + 有标题 + 带旧错误附注 + 旧文字稿（老模型产物）。
      await f.recordings.upsert(
        recording.copyWith(
          status: ProcessingStatus.completed,
          clearError: true,
          denoisedPath: '/data/denoised/r1.wav',
          triage: TriageStatus.confirmed,
          title: '晨会对齐',
        ),
      );
      await f.transcripts.save(
        const Transcript(
          recordingId: 'r1',
          utterances: [Utterance(start: Duration.zero, end: Duration(seconds: 1), text: '检组。')],
        ),
      );
      // 换一批新转写结果（模拟换了模型档位后质量变好）。
      f.transcriber.replaceUtterances([
        const Utterance(
          start: Duration.zero,
          end: Duration(seconds: 2),
          speaker: 1,
          text: '重新识别的完整句子',
        ),
      ]);

      final events = <PipelineProgress>[];
      f.processor.progress.listen(events.add);
      await f.processor.retranscribe('r1');

      // 文字稿被新结果整篇覆盖（先删后插的 save 语义）。
      final transcript = await f.transcripts.byRecording('r1');
      expect(transcript!.utterances.single.text, '重新识别的完整句子');
      // Recording 保持 completed，triage/title 不动，error 被清。
      final after = (await f.recordings.byId('r1'))!;
      expect(after.status, ProcessingStatus.completed);
      expect(after.triage, TriageStatus.confirmed);
      expect(after.title, '晨会对齐');
      expect(after.error, isNull);
      // 有降噪版时不再降噪，转写与分离用降噪版。
      expect(f.denoiser.calls, isEmpty);
      expect(f.transcriber.calls.single, '/data/denoised/r1.wav');
      // 进度：运行中 pending=1 + 当前 id，结束回 idle。
      expect(events.first.pending, 1);
      expect(events.first.currentRecordingId, 'r1');
      expect(events.last, PipelineProgress.idle);
    });

    test('失败：异常原样 rethrow，片段保持 completed，旧文字稿原样保留', () async {
      final f = _Fixture();
      final recording = await f.addRecording('r1');
      await f.recordings.upsert(
        recording.copyWith(
          status: ProcessingStatus.completed,
          triage: TriageStatus.confirmed,
          title: '访谈记录',
        ),
      );
      await f.transcripts.save(
        const Transcript(
          recordingId: 'r1',
          utterances: [Utterance(start: Duration.zero, end: Duration(seconds: 1), text: '旧文字稿')],
        ),
      );
      f.transcriber.error = 'asr crashed';

      await expectLater(f.processor.retranscribe('r1'), throwsA('asr crashed'));

      // 不标 failed：状态、旧文字稿都保持。
      final after = (await f.recordings.byId('r1'))!;
      expect(after.status, ProcessingStatus.completed);
      expect(after.triage, TriageStatus.confirmed);
      expect(after.error, isNull);
      final transcript = await f.transcripts.byRecording('r1');
      expect(transcript!.utterances.single.text, '旧文字稿');
    });

    test('流水线进行中调用抛 StateError（共用防重入位）', () async {
      final f = _Fixture();
      await f.addRecording('r1');
      final gate = Completer<void>();
      final unblockedTranscriber = _GatedTranscriber(gate, f.transcriber);
      final processor = PostProcessor(
        recordings: f.recordings,
        transcripts: f.transcripts,
        denoiser: f.denoiser,
        transcriber: unblockedTranscriber,
        diarizer: f.diarizer,
        dataDir: '/data',
      );

      final running = processor.runNow();
      await unblockedTranscriber.started.future; // 流水线已进入转写（busy 中）
      await expectLater(processor.retranscribe('r1'), throwsStateError);
      gate.complete();
      await running;
    });

    test('音频双空抛 StateError；denoisedPath 缺失时先降噪再回退 rawPath', () async {
      final f = _Fixture();
      // 双空：rawPath 与 denoisedPath 都没有。
      await f.recordings.upsert(
        Recording(
          id: 'cleaned',
          startedAt: testStartedAt,
          duration: const Duration(seconds: 3),
          rawPath: '',
          status: ProcessingStatus.completed,
        ),
      );
      await expectLater(f.processor.retranscribe('cleaned'), throwsStateError);

      // denoisedPath 缺失但有 rawPath：先补降噪，降噪失败回退原始版转写。
      f.denoiser.error = 'denoise down';
      await f.addRecording('r1');
      await expectLater(f.processor.retranscribe('r1'), completes);
      // 降噪失败未阻断：转写退回原始版，片段保持 completed。
      expect(f.transcriber.calls.single, '/raw/r1.wav');
      expect((await f.recordings.byId('r1'))!.status, ProcessingStatus.completed);

      // 降噪恢复后再重转写：走与流水线同款的降噪输出路径，转写用降噪版。
      f.denoiser.error = null;
      await f.processor.retranscribe('r1');
      expect(f.denoiser.calls.single.outputPath, '/data/denoised/r1.wav');
      expect(f.transcriber.calls, hasLength(2));
      expect(f.transcriber.calls.last, '/data/denoised/r1.wav');

      // 不存在的片段。
      await expectLater(f.processor.retranscribe('missing'), throwsStateError);
    });

    test('转写期间片段被彻底删除：静默丢弃结果，不写文字稿、不复活片段、不抛错', () async {
      final f = _Fixture();
      final recording = await f.addRecording('r1');
      await f.recordings.upsert(
        recording.copyWith(status: ProcessingStatus.completed, triage: TriageStatus.confirmed),
      );
      final gate = Completer<void>();
      final gated = _GatedTranscriber(gate, f.transcriber);
      final processor = PostProcessor(
        recordings: f.recordings,
        transcripts: f.transcripts,
        denoiser: f.denoiser,
        transcriber: gated,
        diarizer: f.diarizer,
        dataDir: '/data',
      );

      final running = processor.retranscribe('r1');
      await gated.started.future; // 转写进行中（数秒耗时窗口）
      // 模拟 RecordingTriageActions.deleteNow：不经 _busy 直删行
      // （真实实现还会删音频文件，这里聚焦行删除对收尾 upsert 的影响）。
      await f.recordings.delete('r1');
      gate.complete();
      // 不抛错：调用方无需为「片段已不存在」做特判。
      await expectLater(running, completes);

      // 无新写入：片段不被复活成无音频的 confirmed 僵尸，文字稿也不落库。
      expect(await f.recordings.byId('r1'), isNull);
      expect(await f.transcripts.byRecording('r1'), isNull);
    });

    test('转写期间 triage 被改回 pending：完成后保留 pending 与标题，只刷新处理状态', () async {
      final f = _Fixture();
      final recording = await f.addRecording('r1');
      await f.recordings.upsert(
        recording.copyWith(
          status: ProcessingStatus.completed,
          triage: TriageStatus.confirmed,
          title: '晨会对齐',
        ),
      );
      final gate = Completer<void>();
      final gated = _GatedTranscriber(gate, f.transcriber);
      final processor = PostProcessor(
        recordings: f.recordings,
        transcripts: f.transcripts,
        denoiser: f.denoiser,
        transcriber: gated,
        diarizer: f.diarizer,
        dataDir: '/data',
      );

      final running = processor.retranscribe('r1');
      await gated.started.future;
      // 用户在转写期间反悔（归置动作直写仓库，不经 _busy）。
      final during = (await f.recordings.byId('r1'))!;
      await f.recordings.upsert(during.copyWith(triage: TriageStatus.pending));
      gate.complete();
      await running;

      // 开始时的旧快照（confirmed）没有被写回；只有处理状态被刷新。
      final after = (await f.recordings.byId('r1'))!;
      expect(after.triage, TriageStatus.pending);
      expect(after.status, ProcessingStatus.completed);
      expect(after.title, '晨会对齐');
      // 文字稿照常覆盖为新结果。
      final transcript = await f.transcripts.byRecording('r1');
      expect(transcript!.utterances.map((u) => u.text), ['你好', '在忙什么']);
    });

    test('片段已删除且转写失败（deleteNow 极端时序）：异常原样抛出、不复活片段', () async {
      final f = _Fixture();
      final recording = await f.addRecording('r1');
      await f.recordings.upsert(recording.copyWith(status: ProcessingStatus.completed));
      // deleteNow 已删音频文件 → 转写器读不到文件抛错。
      f.transcriber.error = 'wav file missing';
      final gate = Completer<void>();
      final gated = _GatedTranscriber(gate, f.transcriber);
      final processor = PostProcessor(
        recordings: f.recordings,
        transcripts: f.transcripts,
        denoiser: f.denoiser,
        transcriber: gated,
        diarizer: f.diarizer,
        dataDir: '/data',
      );

      final running = processor.retranscribe('r1');
      await gated.started.future;
      await f.recordings.delete('r1');
      gate.complete();
      // 失败语义照旧：异常原样抛给调用方。
      await expectLater(running, throwsA('wav file missing'));

      // 失败路径从不 upsert：行不被复活。
      expect(await f.recordings.byId('r1'), isNull);
    });
  });

  group('assignSpeakers', () {
    final turns = [
      const SpeakerTurn(start: Duration.zero, end: Duration(seconds: 4), speaker: 1),
      const SpeakerTurn(start: Duration(seconds: 4), end: Duration(seconds: 10), speaker: 2),
    ];

    test('按最大时间重叠归属', () {
      final assigned = assignSpeakers([
        const Utterance(start: Duration.zero, end: Duration(seconds: 10), text: '整段'),
      ], turns);
      // 与说话人 1 重叠 4 秒，与说话人 2 重叠 6 秒。
      expect(assigned.single.speaker, 2);
    });

    test('完全落在一个时间片内', () {
      final assigned = assignSpeakers([
        const Utterance(start: Duration(seconds: 5), end: Duration(seconds: 6), text: '短句'),
      ], turns);
      expect(assigned.single.speaker, 2);
    });

    test('无重叠时取最近的片段（时间片在前）', () {
      final assigned = assignSpeakers(
        [const Utterance(start: Duration(seconds: 10), end: Duration(seconds: 12), text: '之后')],
        [turns[0]],
      );
      expect(assigned.single.speaker, 1);
    });

    test('无重叠时取最近的片段（时间片在后更近）', () {
      final assigned = assignSpeakers([
        const Utterance(start: Duration(seconds: 11), end: Duration(seconds: 12), text: '之后'),
      ], turns);
      // 与 turn1 结束点距 7 秒，与 turn2 结束点距 1 秒。
      expect(assigned.single.speaker, 2);
    });

    test('相接（零重叠）按间距 0 归属，并列时取靠前的', () {
      final assigned = assignSpeakers([
        const Utterance(start: Duration(seconds: 4), end: Duration(seconds: 5), text: '接缝'),
      ], turns);
      // 与 turn1 相接（gap 0）、与 turn2 重叠 1 秒 → 取重叠。
      expect(assigned.single.speaker, 2);
      final touching = assignSpeakers([
        const Utterance(start: Duration(seconds: 2), end: Duration(seconds: 4), text: '贴边'),
      ], turns);
      // 与 turn1 重叠 2 秒、与 turn2 相接 gap 0 → 取重叠的 turn1。
      expect(touching.single.speaker, 1);
    });

    test('时间片为空时 speaker 置 null', () {
      final assigned = assignSpeakers([
        const Utterance(start: Duration.zero, end: Duration(seconds: 1), text: '无人'),
      ], const []);
      expect(assigned.single.speaker, isNull);
      expect(assigned.single.text, '无人');
    });
  });

  group('说话人簇 id 重编号（2026-10-19 第 3 轮走查 F5）', () {
    test('非连续簇 id 按时间首现重排为 1..K（真机实测 {1,10,11}）', () {
      final turns = [
        const SpeakerTurn(start: Duration(seconds: 30), end: Duration(seconds: 40), speaker: 11),
        const SpeakerTurn(start: Duration.zero, end: Duration(seconds: 5), speaker: 1),
        const SpeakerTurn(start: Duration(seconds: 5), end: Duration(seconds: 20), speaker: 10),
        const SpeakerTurn(start: Duration(seconds: 40), end: Duration(seconds: 50), speaker: 10),
      ];
      final renumbered = renumberSpeakerTurns(turns);
      // 时间升序后首现顺序：1(→1)、10(→2)、11(→3)；同一簇保持同号。
      expect(renumbered.map((t) => t.speaker), [1, 2, 3, 2]);
      // 时间与时长不变。
      expect(renumbered.first.start, Duration.zero);
      expect(renumbered.last.end, const Duration(seconds: 50));
    });

    test('句子级重排：按传入顺序首现定号、不改顺序；null 保持 null 且不占编号', () {
      final utterances = [
        const Utterance(
          start: Duration(seconds: 10),
          end: Duration(seconds: 12),
          text: '乙',
          speaker: 7,
        ),
        const Utterance(start: Duration.zero, end: Duration(seconds: 5), text: '甲', speaker: 38),
        const Utterance(start: Duration(seconds: 12), end: Duration(seconds: 14), text: '丙'),
        const Utterance(
          start: Duration(seconds: 14),
          end: Duration(seconds: 16),
          text: '丁',
          speaker: 38,
        ),
      ];
      final renumbered = renumberUtteranceSpeakers(utterances);
      expect(renumbered.map((u) => u.speaker), [1, 2, null, 2]);
      expect(renumbered.map((u) => u.text), ['乙', '甲', '丙', '丁']);
    });

    test('已连续的编号保持不变（幂等）', () {
      final turns = [
        const SpeakerTurn(start: Duration.zero, end: Duration(seconds: 1), speaker: 1),
        const SpeakerTurn(start: Duration(seconds: 1), end: Duration(seconds: 2), speaker: 2),
      ];
      expect(renumberSpeakerTurns(turns), turns);
      final utterances = [
        const Utterance(start: Duration.zero, end: Duration(seconds: 1), text: 'a', speaker: 1),
      ];
      expect(renumberUtteranceSpeakers(utterances), utterances);
    });

    test('空列表与单元素原样返回', () {
      expect(renumberSpeakerTurns(const <SpeakerTurn>[]), const <SpeakerTurn>[]);
      expect(renumberUtteranceSpeakers(const <Utterance>[]), const <Utterance>[]);
    });
  });
}

/// 转写假件包装：用 Completer 挡住完成时机，用于验证防重入。
class _GatedTranscriber implements Transcriber {
  _GatedTranscriber(this.gate, this.inner);

  final Completer<void> gate;
  final Transcriber inner;
  final calls = <String>[];
  final started = Completer<void>();

  @override
  Future<List<Utterance>> transcribe(String wavPath) async {
    calls.add(wavPath);
    started.complete();
    await gate.future;
    return inner.transcribe(wavPath);
  }
}

/// 电源状态假件：isCharging 永远抛错。
class _ThrowingPowerState implements PowerState {
  @override
  Future<bool> isCharging() async => throw StateError('battery service unavailable');

  @override
  Stream<bool> watchCharging() => const Stream.empty();
}
