/// 端到端验收：数据层与总结（真实 drift + SQLite FTS5 检索、每日总结服务 + 本地假
/// Claude 协议服务器、保留策略真实删文件）。
///
/// 覆盖产品需求：
/// 7. 全文检索：2 字中文词与 3 字以上词都能命中；
/// 8. 每日总结：请求体只有文字（不含文件路径/.wav）、含 `[HH:mm:ss] 说话人 N：` 行与
///    术语表；markdown 写入 summaries/YYYY-MM-DD.md；DB 有总结；空的一天不发请求；
/// 9. 保留策略：31 天前 → 删原始、留降噪与文字稿；91 天前 → 降噪也删、文字稿仍在。
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:echo_acceptance/echo_acceptance.dart';
import 'package:echo_core/echo_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final fixturesDir = Directory.systemTemp.createTempSync('echo_acceptance_data');

  tearDownAll(() {
    fixturesDir.deleteSync(recursive: true);
  });

  group('需求 7：中文全文检索', () {
    test('2 字词与 3 字以上词都能命中', () async {
      final dataDir = await Directory.systemTemp.createTemp('echo_case7');
      final app = AcceptanceApp(dataDir);
      try {
        final now = DateTime(2026, 10, 12, 9, 30);
        await app.recordings.upsert(
          Recording(
            id: 'case7-a',
            startedAt: now,
            duration: const Duration(minutes: 1),
            rawPath: '/x/a.wav',
          ),
        );
        await app.recordings.upsert(
          Recording(
            id: 'case7-b',
            startedAt: now.add(const Duration(hours: 1)),
            duration: const Duration(minutes: 1),
            rawPath: '/x/b.wav',
          ),
        );
        await app.transcripts.save(
          Transcript(
            recordingId: 'case7-a',
            utterances: const [
              Utterance(
                start: Duration.zero,
                end: Duration(seconds: 3),
                text: '今天讨论了 Flutter 版本升级的计划。',
                speaker: 1,
              ),
              Utterance(
                start: Duration(seconds: 4),
                end: Duration(seconds: 7),
                text: '下午的团建安排发到群里了。',
                speaker: 2,
              ),
            ],
          ),
        );
        await app.transcripts.save(
          Transcript(
            recordingId: 'case7-b',
            utterances: const [
              Utterance(
                start: Duration.zero,
                end: Duration(seconds: 3),
                text: '明天的版本升级要做回归测试。',
                speaker: 1,
              ),
            ],
          ),
        );

        // 2 字词：FTS5 trigram 要求 ≥3 字符，实现回退 LIKE。
        final two = await app.transcripts.search('升级');
        expect(two, isNotEmpty, reason: '2 字词「升级」应命中');
        expect(two.map((h) => h.recordingId), containsAll(['case7-a', 'case7-b']));
        expect(two.every((h) => h.utterance.text.contains('升级')), isTrue);

        // 3 字词走 FTS MATCH。
        final three = await app.transcripts.search('团建安排');
        expect(three, isNotEmpty, reason: '3 字词「团建安排」应命中');
        expect(three.single.recordingId, 'case7-a');

        // 4 字词走 FTS MATCH。
        final four = await app.transcripts.search('版本升级');
        expect(four.map((h) => h.recordingId), containsAll(['case7-a', 'case7-b']));

        // 检索结果按时间倒序：后开始的片段在前。
        final ordered = await app.transcripts.search('版本升级');
        expect(ordered.first.recordingId, 'case7-b');
      } finally {
        await app.dispose();
        await dataDir.delete(recursive: true);
      }
    });
  });

  group('需求 8：每日总结', () {
    test('请求只含文字与术语表；markdown 与 DB 落地；空的一天不发请求', () async {
      final dataDir = await Directory.systemTemp.createTemp('echo_case8');
      final app = AcceptanceApp(dataDir);
      final server = FakeLlmServer();
      await server.start();
      final notifier = RecordingNotifier();
      try {
        final day = DateTime(2026, 10, 12);
        final rawPath = '${dataDir.path}/raw/2026-10-12/case8.wav';
        File(rawPath).parent.createSync(recursive: true);
        File(rawPath).writeAsBytesSync(List.filled(16, 0));
        await app.recordings.upsert(
          Recording(
            id: 'case8-1',
            startedAt: DateTime(2026, 10, 12, 9, 30, 15),
            duration: const Duration(minutes: 2),
            rawPath: rawPath,
            status: ProcessingStatus.completed,
            // 产品定稿：总结只收「肯定 + 已确认」，夹具必须显式确认。
            triage: TriageStatus.confirmed,
          ),
        );
        // 反向断言：未确认（processing/pending）的片段不参与总结。
        await app.recordings.upsert(
          Recording(
            id: 'case8-pending',
            startedAt: DateTime(2026, 10, 12, 10, 0),
            duration: const Duration(minutes: 1),
            rawPath: rawPath,
            status: ProcessingStatus.completed,
            triage: TriageStatus.pending,
          ),
        );
        await app.transcripts.save(
          Transcript(
            recordingId: 'case8-pending',
            utterances: const [
              Utterance(
                start: Duration.zero,
                end: Duration(seconds: 4),
                text: '这段待确认的对话不应进入总结。',
                speaker: 1,
              ),
            ],
          ),
        );
        await app.transcripts.save(
          Transcript(
            recordingId: 'case8-1',
            utterances: const [
              Utterance(
                start: Duration.zero,
                end: Duration(seconds: 4),
                text: '今天我们讨论了版本升级的计划。',
                speaker: 1,
              ),
              Utterance(
                start: Duration(seconds: 5),
                end: Duration(seconds: 9),
                text: '好的，TodayEcho 的待办我来跟进。',
                speaker: 2,
              ),
            ],
          ),
        );

        // llmModel 显式给出：默认值已改为空（公开版不预填厂商模型名），
        // 这里继续验证「设置里的模型名流入请求体与总结记录」这一行为。
        final settings = AppSettings(glossary: ['TodayEcho', 'Flutter'], llmModel: 'glm-4.7');
        final service = app.newSummaryService(
          server: server,
          settings: settings,
          notifier: notifier,
        );
        final summary = await service.generateNow(day);

        // 请求：只发了一次，body 只有文字。
        expect(server.bodies, hasLength(1), reason: '当天有文字稿 → 恰好 1 次大模型请求');
        final body = server.bodies.single;
        final bodyText = body.toString();
        expect(bodyText.contains('.wav'), isFalse, reason: '请求体不应包含 .wav 文件信息');
        expect(bodyText.contains(rawPath), isFalse, reason: '请求体不应包含文件路径');
        expect(bodyText.contains(dataDir.path), isFalse, reason: '请求体不应包含数据目录路径');
        final system = server.systemOfLast();
        expect(system, contains('术语表'));
        expect(system, contains('TodayEcho'));
        final userContent = server.userContentOfLast();
        expect(userContent, contains('[09:30:15] 说话人 1：今天我们讨论了版本升级的计划。'));
        expect(userContent, contains('[09:30:20] 说话人 2：好的，TodayEcho 的待办我来跟进。'));
        expect(
          userContent.contains('这段待确认的对话不应进入总结。'),
          isFalse,
          reason: '待确认（pending）片段不应参与总结',
        );
        expect(body['model'], 'glm-4.7');

        // markdown 写到 summaries/YYYY-MM-DD.md；DB 有总结。
        final expectedFile = File('${dataDir.path}/summaries/2026-10-12.md');
        expect(expectedFile.existsSync(), isTrue, reason: '总结 markdown 应写入 summaries/ 目录');
        expect(summary.localPath, expectedFile.path);
        expect(summary.markdown, startsWith('# 今日回响 · 2026-10-12'));
        expect(summary.markdown, contains(FakeLlmServer.responseMarkdown));
        final saved = await app.summaries.byDay(day);
        expect(saved, isNotNull);
        expect(saved!.markdown, summary.markdown);
        expect(saved.model, 'glm-4.7');
        expect(notifier.notifications, hasLength(1));

        // 空的一天：不发请求，直接生成「今天没有录到对话」。
        final emptyDay = DateTime(2026, 10, 11);
        final empty = await service.generateNow(emptyDay);
        expect(server.bodies, hasLength(1), reason: '没有文字稿的一天不应请求大模型');
        expect(empty.markdown, contains('今天没有录到对话'));
        expect(empty.model, '');
        expect(File('${dataDir.path}/summaries/2026-10-11.md').existsSync(), isTrue);
        expect((await app.summaries.byDay(emptyDay))!.markdown, empty.markdown);
      } finally {
        await server.close();
        await app.dispose();
        await dataDir.delete(recursive: true);
      }
    });
  });

  group('需求 9：保留策略', () {
    test('31 天前删原始留降噪；91 天前降噪也删；文字稿始终保留', () async {
      final dataDir = await Directory.systemTemp.createTemp('echo_case9');
      final app = AcceptanceApp(dataDir);
      try {
        final now = DateTime.now();
        Uint8List fileContent() => Uint8List.fromList(List.filled(32, 7));
        Future<String> makeFile(String name) async {
          final path = '${dataDir.path}/$name';
          File(path).writeAsBytesSync(fileContent());
          return path;
        }

        final rawA = await makeFile('raw_a.wav');
        final denA = await makeFile('den_a.wav');
        final rawB = await makeFile('raw_b.wav');
        final denB = await makeFile('den_b.wav');
        await app.recordings.upsert(
          Recording(
            id: 'case9-a',
            startedAt: now.subtract(const Duration(days: 31)),
            duration: const Duration(minutes: 1),
            rawPath: rawA,
            denoisedPath: denA,
            status: ProcessingStatus.completed,
          ),
        );
        await app.recordings.upsert(
          Recording(
            id: 'case9-b',
            startedAt: now.subtract(const Duration(days: 91)),
            duration: const Duration(minutes: 1),
            rawPath: rawB,
            denoisedPath: denB,
            status: ProcessingStatus.completed,
          ),
        );
        await app.transcripts.save(
          Transcript(
            recordingId: 'case9-a',
            utterances: const [
              Utterance(
                start: Duration.zero,
                end: Duration(seconds: 1),
                text: '一个月前的对话。',
                speaker: 1,
              ),
            ],
          ),
        );
        await app.transcripts.save(
          Transcript(
            recordingId: 'case9-b',
            utterances: const [
              Utterance(
                start: Duration.zero,
                end: Duration(seconds: 1),
                text: '三个月前的对话。',
                speaker: 1,
              ),
            ],
          ),
        );

        final report = await app.newCleaner().clean(settings: const AppSettings());

        // 统计。
        expect(report.deletedRawFiles, 2);
        expect(report.deletedDenoisedFiles, 1);
        expect(report.failedPaths, isEmpty);

        // 31 天前：原始删除，降噪保留。
        expect(File(rawA).existsSync(), isFalse, reason: '超过 30 天的原始音频应被删除');
        expect(File(denA).existsSync(), isTrue, reason: '未超过 90 天的降噪音频应保留');

        // 91 天前：原始与降噪都删除。
        expect(File(rawB).existsSync(), isFalse);
        expect(File(denB).existsSync(), isFalse, reason: '超过 90 天的降噪音频应被删除');

        // 文字稿永久保留。
        expect((await app.transcripts.byRecording('case9-a'))!.plainText, contains('一个月前'));
        expect((await app.transcripts.byRecording('case9-b'))!.plainText, contains('三个月前'));

        // DB 路径回填：删除的置空，保留的不动。
        final a = (await app.recordings.byId('case9-a'))!;
        expect(a.rawPath, '');
        expect(a.denoisedPath, denA);
        final b = (await app.recordings.byId('case9-b'))!;
        expect(b.rawPath, '');
        expect(b.denoisedPath, '');
      } finally {
        await app.dispose();
        await dataDir.delete(recursive: true);
      }
    });
  });
}
