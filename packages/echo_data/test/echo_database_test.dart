/// 数据库层测试：SQLite/trigram 支持、PRAGMA 行为、WAL、级联删除。
library;

import 'dart:io';

import 'package:drift/native.dart';
import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'helpers.dart';

void main() {
  tearDown(() async {
    // 每个用例独立建库，无需逐个关闭；如需共享可在此统一收口。
  });

  test('运行时 SQLite 版本 >= 3.34，支持 FTS5 trigram 分词器', () async {
    final db = openTestDb();
    addTearDown(db.close);

    final version = await db.sqliteVersion();
    final parts = version.split('.').map(int.parse).toList();
    final supportsTrigram = parts[0] > 3 || (parts[0] == 3 && parts[1] >= 34);
    expect(supportsTrigram, isTrue, reason: 'sqlite $version 不支持 trigram');
  });

  test('beforeOpen 启用 foreign_keys', () async {
    final db = openTestDb();
    addTearDown(db.close);

    final row = await db.customSelect('PRAGMA foreign_keys').getSingle();
    expect(row.read<int>('foreign_keys'), 1);
  });

  test('文件数据库启用 WAL 日志模式', () async {
    final dir = await Directory.systemTemp.createTemp('echo_data_test');
    addTearDown(() => dir.delete(recursive: true));
    final db = EchoDatabase(NativeDatabase(File('${dir.path}/echo.sqlite')));
    addTearDown(db.close);

    final row = await db.customSelect('PRAGMA journal_mode').getSingle();
    expect(row.read<String>('journal_mode'), 'wal');
  });

  test('删除录音级联删除其句子（外键生效）', () async {
    final db = openTestDb();
    addTearDown(db.close);

    final recordings = DriftRecordingRepository(db);
    final transcripts = DriftTranscriptRepository(db);
    final r = makeRecording('r1', DateTime(2026, 10, 12, 9));
    await recordings.upsert(r);
    await transcripts.save(
      const Transcript(
        recordingId: 'r1',
        utterances: [Utterance(start: Duration.zero, end: Duration(seconds: 1), text: '你好')],
      ),
    );
    expect(await transcripts.byRecording('r1'), isNotNull);

    await recordings.delete('r1');
    expect(await recordings.byId('r1'), isNull);
    expect(await transcripts.byRecording('r1'), isNull);
  });

  test('rebuildFts 重建索引后检索恢复（索引与内容表不一致的自愈手段）', () async {
    final db = openTestDb();
    addTearDown(db.close);

    final recordings = DriftRecordingRepository(db);
    final transcripts = DriftTranscriptRepository(db);
    await recordings.upsert(makeRecording('r1', DateTime(2026, 10, 12, 9)));
    await transcripts.save(
      const Transcript(
        recordingId: 'r1',
        utterances: [Utterance(start: Duration.zero, end: Duration(seconds: 1), text: '回声测试内容')],
      ),
    );
    expect((await transcripts.search('回声测试')), isNotEmpty); // 前置：FTS 正常命中

    // 模拟索引损坏/失同步：清空 FTS 索引（外部内容表不受影响）。
    await db.customStatement("INSERT INTO $utterancesFtsName($utterancesFtsName) VALUES ('delete-all')");
    expect(await transcripts.search('回声测试'), isEmpty); // 索引空了

    await db.rebuildFts();
    expect((await transcripts.search('回声测试')), isNotEmpty); // 重建后恢复
  });

  test('schema v1 → v2 迁移：completed 落 pending，其余落 processing（宁可慢一步也不误删）', () async {
    // 用 v1 版本的手写 DDL 建旧库，再以 schemaVersion 2 打开触发 onUpgrade。
    final dir = await Directory.systemTemp.createTemp('echo_migration_test');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/echo.sqlite');

    // v1 表结构：无 triage / triage_note / trashed_at_ms / trash_retention_days / title。
    // 直接用 sqlite3 建旧库（绕过 drift，保证 user_version=1）。
    final oldDb = sqlite3.open(file.path);
    oldDb.execute('''
CREATE TABLE recordings (
  id TEXT NOT NULL PRIMARY KEY,
  started_at_ms INTEGER NOT NULL,
  duration_ms INTEGER NOT NULL,
  raw_path TEXT NOT NULL,
  denoised_path TEXT NULL,
  status INTEGER NOT NULL,
  error TEXT NULL
);
CREATE TABLE utterances (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  recording_id TEXT NOT NULL REFERENCES recordings(id) ON DELETE CASCADE,
  idx INTEGER NOT NULL,
  start_ms INTEGER NOT NULL,
  end_ms INTEGER NOT NULL,
  body TEXT NOT NULL,
  speaker INTEGER NULL,
  UNIQUE(recording_id, idx)
);
CREATE TABLE summaries (
  day_key TEXT NOT NULL PRIMARY KEY,
  markdown TEXT NOT NULL,
  created_at_ms INTEGER NOT NULL,
  model TEXT NOT NULL,
  local_path TEXT NULL,
  feishu_url TEXT NULL
);
CREATE TABLE settings (
  key TEXT NOT NULL PRIMARY KEY,
  payload TEXT NOT NULL
);
''');
    // 两条旧数据：一条处理完成、一条还在处理。
    oldDb.execute(
      "INSERT INTO recordings (id, started_at_ms, duration_ms, raw_path, status) VALUES "
      "('done', 1000, 2000, '/raw/done.wav', ${ProcessingStatus.completed.index}), "
      "('wip', 3000, 4000, '/raw/wip.wav', ${ProcessingStatus.denoised.index})",
    );
    oldDb.execute('PRAGMA user_version = 1');
    oldDb.dispose();

    // 以 v2 打开同一文件，触发迁移。
    final db = EchoDatabase(NativeDatabase(file));
    addTearDown(db.close);
    final recordings = DriftRecordingRepository(db);

    final done = await recordings.byId('done');
    expect(done, isNotNull);
    expect(done!.triage, TriageStatus.pending); // completed → 待确认
    expect(done.triageNote, isNull);
    expect(done.trashedAt, isNull);
    expect(done.trashRetentionDays, isNull);
    expect(done.title, isNull);

    final wip = await recordings.byId('wip');
    expect(wip!.triage, TriageStatus.processing); // 未完成 → processing

    // 迁移后 FTS 可用（迁移路径不建 FTS 表时 rebuildFts 会炸；这里验证检索通路）。
    final transcripts = DriftTranscriptRepository(db);
    expect(await transcripts.search('任意'), isEmpty); // 无文字稿但不报错
  });
}
