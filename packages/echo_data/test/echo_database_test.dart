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
    await db.customStatement(
      "INSERT INTO $utterancesFtsName($utterancesFtsName) VALUES ('delete-all')",
    );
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
      'INSERT INTO recordings (id, started_at_ms, duration_ms, raw_path, status) VALUES '
      "('done', 1000, 2000, '/raw/done.wav', ${ProcessingStatus.completed.index}), "
      "('wip', 3000, 4000, '/raw/wip.wav', ${ProcessingStatus.denoised.index})",
    );
    oldDb.execute('PRAGMA user_version = 1');
    oldDb.close();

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

    // 迁移后 FTS 必须已补建：用 3 字以上查询真正走 MATCH（2 字查询会走
    // LIKE 回退，即便 FTS 表不存在也会「假阳性」通过）。
    final ftsTable = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name = '$utterancesFtsName'",
        )
        .getSingle();
    expect(ftsTable.read<String>('name'), utterancesFtsName);
    final transcripts = DriftTranscriptRepository(db);
    await transcripts.save(
      const Transcript(
        recordingId: 'done',
        utterances: [Utterance(start: Duration.zero, end: Duration(seconds: 1), text: '迁移后的回声内容')],
      ),
    );
    final migratedHits = await transcripts.search('迁移后');
    expect(migratedHits.single.recordingId, 'done');
    expect(await transcripts.search('任意'), isEmpty); // 无匹配但不报错

    // v1 → v3 一次升级里也要建出 app_config（顺序走完 v2 与 v3）。
    final configRows = await db
        .customSelect("SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'app_config'")
        .get();
    expect(configRows, hasLength(1));
    expect(await DriftConfigStore(db).read(ConfigKeys.modelTier), isNull); // 可读写
  });

  test('FTS 索引缺失时 3 字以上查询回退 LIKE 并记日志（创建失败路径）', () async {
    final db = openTestDb();
    addTearDown(db.close);
    final logs = <String>[];
    setEchoLogSink(logs.add);
    addTearDown(() => setEchoLogSink(null));

    final recordings = DriftRecordingRepository(db);
    final transcripts = DriftTranscriptRepository(db);
    await recordings.upsert(makeRecording('r1', DateTime(2026, 10, 12, 9)));
    await transcripts.save(
      const Transcript(
        recordingId: 'r1',
        utterances: [Utterance(start: Duration.zero, end: Duration(seconds: 1), text: '索引缺失仍能搜索')],
      ),
    );

    // 模拟迁移中 FTS 创建失败 / 索引表事后丢失：删触发器与虚表，只留内容表。
    for (final trigger in ['utterances_fts_ai', 'utterances_fts_ad', 'utterances_fts_au']) {
      await db.customStatement('DROP TRIGGER IF EXISTS $trigger');
    }
    await db.customStatement('DROP TABLE IF EXISTS $utterancesFtsName');

    final hits = await transcripts.search('索引缺');
    expect(hits.single.recordingId, 'r1');
    expect(logs.any((line) => line.contains('FTS 查询失败')), isTrue);
  });

  test('schema v2 → v3 迁移：新建 app_config 表，旧数据保持可读', () async {
    // 用 v2 版本的手写 DDL 建旧库，再以 schemaVersion 3 打开触发 onUpgrade。
    final dir = await Directory.systemTemp.createTemp('echo_migration_v3_test');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/echo.sqlite');

    final oldDb = sqlite3.open(file.path);
    oldDb.execute('''
CREATE TABLE recordings (
  id TEXT NOT NULL PRIMARY KEY,
  started_at_ms INTEGER NOT NULL,
  duration_ms INTEGER NOT NULL,
  raw_path TEXT NOT NULL,
  denoised_path TEXT NULL,
  status INTEGER NOT NULL,
  error TEXT NULL,
  triage INTEGER NOT NULL DEFAULT 0,
  triage_note TEXT NULL,
  trashed_at_ms INTEGER NULL,
  trash_retention_days INTEGER NULL,
  title TEXT NULL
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
  day TEXT NOT NULL PRIMARY KEY,
  markdown TEXT NOT NULL,
  generated_at_ms INTEGER NOT NULL,
  model TEXT NOT NULL,
  local_path TEXT NULL,
  feishu_doc_url TEXT NULL
);
CREATE TABLE settings (
  id INTEGER NOT NULL PRIMARY KEY,
  payload TEXT NOT NULL
);
''');
    oldDb.execute(
      'INSERT INTO recordings (id, started_at_ms, duration_ms, raw_path, status, triage) '
      "VALUES ('old', 1000, 2000, '/raw/old.wav', ${ProcessingStatus.completed.index}, "
      '${TriageStatus.pending.index})',
    );
    oldDb.execute('PRAGMA user_version = 2');
    oldDb.close();

    final db = EchoDatabase(NativeDatabase(file));
    addTearDown(db.close);

    // 新表已建、旧表数据还在。
    final table = await db
        .customSelect("SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'app_config'")
        .getSingle();
    expect(table.read<String>('name'), 'app_config');

    final recordings = DriftRecordingRepository(db);
    final old = await recordings.byId('old');
    expect(old, isNotNull);
    expect(old!.triage, TriageStatus.pending);

    final settings = await DriftSettingsRepository(db).load();
    expect(settings.silenceTimeoutMinutes, 3); // 旧 payload 缺字段回落默认

    // 新表可正常读写。
    final config = DriftConfigStore(db);
    await config.write(ConfigKeys.modelTier, 'high');
    expect(await config.read(ConfigKeys.modelTier), 'high');
  });

  test('schema v3 → v4 迁移：新建 weekly_summaries 表，旧数据保持可读', () async {
    // 用 v3 版本的手写 DDL 建旧库（含 app_config），再以 schemaVersion 4 打开触发 onUpgrade。
    final dir = await Directory.systemTemp.createTemp('echo_migration_v4_test');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/echo.sqlite');

    final oldDb = sqlite3.open(file.path);
    oldDb.execute('''
CREATE TABLE recordings (
  id TEXT NOT NULL PRIMARY KEY,
  started_at_ms INTEGER NOT NULL,
  duration_ms INTEGER NOT NULL,
  raw_path TEXT NOT NULL,
  denoised_path TEXT NULL,
  status INTEGER NOT NULL,
  error TEXT NULL,
  triage INTEGER NOT NULL DEFAULT 0,
  triage_note TEXT NULL,
  trashed_at_ms INTEGER NULL,
  trash_retention_days INTEGER NULL,
  title TEXT NULL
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
  day TEXT NOT NULL PRIMARY KEY,
  markdown TEXT NOT NULL,
  generated_at_ms INTEGER NOT NULL,
  model TEXT NOT NULL,
  local_path TEXT NULL,
  feishu_doc_url TEXT NULL
);
CREATE TABLE settings (
  id INTEGER NOT NULL PRIMARY KEY,
  payload TEXT NOT NULL
);
CREATE TABLE app_config (
  key TEXT NOT NULL PRIMARY KEY,
  value TEXT NOT NULL
);
''');
    oldDb.execute(
      'INSERT INTO summaries (day, markdown, generated_at_ms, model) '
      "VALUES ('2026-10-12', '# 旧日总结', 1000, 'glm-4.7')",
    );
    oldDb.execute("INSERT INTO app_config (key, value) VALUES ('model.tier', 'high')");
    oldDb.execute('PRAGMA user_version = 3');
    oldDb.close();

    final db = EchoDatabase(NativeDatabase(file));
    addTearDown(db.close);

    // 新表已建、旧数据还在。
    final table = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'weekly_summaries'",
        )
        .getSingle();
    expect(table.read<String>('name'), 'weekly_summaries');

    final daily = DriftSummaryRepository(db);
    expect((await daily.byDay(DateTime(2026, 10, 12)))!.markdown, '# 旧日总结');

    // 周总结新表可正常读写，且不动每日总结。
    final weekly = DriftWeeklySummaryRepository(db);
    expect(await weekly.byWeekStart(DateTime(2026, 10, 12)), isNull);
    await weekly.save(
      WeeklySummary(
        weekStart: DateTime(2026, 10, 12),
        markdown: '# 本周回响',
        createdAt: DateTime(2026, 10, 18, 20),
      ),
    );
    expect((await weekly.byWeekStart(DateTime(2026, 10, 12)))!.markdown, '# 本周回响');
    expect((await daily.byDay(DateTime(2026, 10, 12)))!.markdown, '# 旧日总结');

    expect(await DriftConfigStore(db).read(ConfigKeys.modelTier), 'high');
  });

  /// 建 v4 旧库（v3 DDL + app_config，同 v3→v4 用例口径），并按需预置
  /// secret.* 键与中转表残留（模拟「INSERT 后崩溃」的半迁移状态）。
  Future<Directory> createV4Db({
    Map<String, String> secretKeys = const {},
    bool presetMigratedSecrets = false,
  }) async {
    final dir = await Directory.systemTemp.createTemp('echo_migration_v5_test');
    final file = File('${dir.path}/echo.sqlite');
    final oldDb = sqlite3.open(file.path);
    oldDb.execute('''
CREATE TABLE recordings (
  id TEXT NOT NULL PRIMARY KEY,
  started_at_ms INTEGER NOT NULL,
  duration_ms INTEGER NOT NULL,
  raw_path TEXT NOT NULL,
  denoised_path TEXT NULL,
  status INTEGER NOT NULL,
  error TEXT NULL,
  triage INTEGER NOT NULL DEFAULT 0,
  triage_note TEXT NULL,
  trashed_at_ms INTEGER NULL,
  trash_retention_days INTEGER NULL,
  title TEXT NULL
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
  day TEXT NOT NULL PRIMARY KEY,
  markdown TEXT NOT NULL,
  generated_at_ms INTEGER NOT NULL,
  model TEXT NOT NULL,
  local_path TEXT NULL,
  feishu_doc_url TEXT NULL
);
CREATE TABLE settings (
  id INTEGER NOT NULL PRIMARY KEY,
  payload TEXT NOT NULL
);
CREATE TABLE app_config (
  key TEXT NOT NULL PRIMARY KEY,
  value TEXT NOT NULL
);
''');
    for (final entry in secretKeys.entries) {
      oldDb.execute(
        "INSERT INTO app_config (key, value) VALUES ('${entry.key}', '${entry.value}')",
      );
    }
    if (presetMigratedSecrets) {
      // 模拟旧版非原子迁移的崩溃产物：INSERT 已跑、DELETE 未跑（或重跑）。
      oldDb.execute(
        'CREATE TABLE migrated_secrets (id TEXT NOT NULL PRIMARY KEY, value TEXT NOT NULL)',
      );
      for (final entry in secretKeys.entries) {
        oldDb.execute(
          "INSERT INTO migrated_secrets (id, value) VALUES ('${entry.key}', '${entry.value}')",
        );
      }
    }
    oldDb.execute('PRAGMA user_version = 4');
    oldDb.close();
    return dir;
  }

  test('schema v4 → v5 迁移：secret.* 三键搬进 migrated_secrets 并从 app_config 删除', () async {
    final dir = await createV4Db(
      secretKeys: const {
        'secret.llm.api_key': 'sk-old',
        'secret.asr.api_key': 'asr-old',
        'secret.feishu.app_secret': 'fs-old',
        'model.tier': 'high', // 非 secret 键不搬。
      },
    );
    addTearDown(() => dir.delete(recursive: true));

    final db = EchoDatabase(NativeDatabase(File('${dir.path}/echo.sqlite')));
    addTearDown(db.close);

    final carried = await SecretCarryover(db).readCarriedSecrets();
    expect(carried.llmApiKey, 'sk-old');
    expect(carried.asrApiKey, 'asr-old');
    expect(carried.feishuAppSecret, 'fs-old');

    // 原键已删，非 secret 键保留。
    expect(await DriftConfigStore(db).read(ConfigKeys.modelTier), 'high');
    final leftover = await db
        .customSelect("SELECT COUNT(*) AS n FROM app_config WHERE key LIKE 'secret.%'")
        .getSingle();
    expect(leftover.read<int>('n'), 0);
  });

  test('schema v4 → v5 迁移幂等：中转表已有残留（崩溃产物）时重跑不炸且数据不丢', () async {
    // 模拟非原子迁移在 INSERT 后 DELETE 前崩溃：中转表已有同键数据、
    // app_config 原键还在。重跑迁移必须完成搬运（OR IGNORE 跳过重复），
    // 而不是撞主键 UNIQUE 异常导致库打不开。
    final dir = await createV4Db(
      secretKeys: const {'secret.llm.api_key': 'sk-old', 'secret.feishu.app_secret': 'fs-old'},
      presetMigratedSecrets: true,
    );
    addTearDown(() => dir.delete(recursive: true));

    final db = EchoDatabase(NativeDatabase(File('${dir.path}/echo.sqlite')));
    addTearDown(db.close);

    final carried = await SecretCarryover(db).readCarriedSecrets();
    expect(carried.llmApiKey, 'sk-old');
    expect(carried.feishuAppSecret, 'fs-old');

    final leftover = await db
        .customSelect("SELECT COUNT(*) AS n FROM app_config WHERE key LIKE 'secret.%'")
        .getSingle();
    expect(leftover.read<int>('n'), 0);
  });
}
