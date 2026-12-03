/// drift 数据库 `EchoDatabase`：连接打开、schema 版本与迁移、FTS5 全文索引。
library;

import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
// 生成代码（part 文件）直接引用 ProcessingStatus，需在本库导入。
import 'package:echo_core/echo_core.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'echo_tables.dart';

part 'echo_database.g.dart';

/// 数据库文件名（位于 [EchoDatabase.open] 指定的目录内）。
const String databaseFileName = 'echo.sqlite';

/// 全文索引虚表名：以 utterances 为外部内容表、trigram 分词。
const String utterancesFtsName = 'utterances_fts';

/// 录音片段表名（v2 迁移里手写 SQL 用）。
const String recordingsTableName = 'recordings';

@DriftDatabase(
  tables: [
    Recordings,
    Utterances,
    Summaries,
    WeeklySummaries,
    Settings,
    AppConfigEntries,
    MigratedSecrets,
  ],
)
class EchoDatabase extends _$EchoDatabase {
  /// 测试或高级用法：直接注入执行器（如 `NativeDatabase.memory()`）。
  EchoDatabase(super.executor);

  /// 生产用法：打开 `echo.sqlite`。
  ///
  /// [directory] 为数据库所在目录；省略时使用平台的 application support 目录
  /// （app 层一般传 EchoPaths 的 `db` 子目录，便于统一管理数据目录）。
  EchoDatabase.open({Directory? directory}) : super(_openConnection(directory)) {
    EchoLog.debug(
      '数据',
      '创建数据库连接：'
          '${directory == null ? '默认 application support 目录' : '目录 ${p.basename(directory.path)}'}'
          '（$databaseFileName）',
    );
  }

  static DatabaseConnection _openConnection(Directory? directory) {
    return driftDatabase(
      name: p.withoutExtension(databaseFileName),
      native: DriftNativeOptions(
        databaseDirectory: () async {
          if (directory != null) {
            return directory;
          }
          return getApplicationSupportDirectory();
        },
      ),
    );
  }

  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      final watch = Stopwatch()..start();
      await m.createAll();
      await _createFts();
      echoLog(
        '数据',
        '数据库首次创建完成（schema v$schemaVersion，含 FTS 索引，'
            '耗时 ${watch.elapsedMilliseconds}ms）',
      );
    },
    onUpgrade: (m, from, to) async {
      final watch = Stopwatch()..start();
      echoLog('数据', '数据库迁移开始：v$from → v$to');
      if (from == 1 && to >= 2) {
        // v2：任务意义三分类（triage / triageNote / trashedAtMs /
        // trashRetentionDays / title）。
        // 已有行的 triage 用 withDefault 落 processing，随后按处理状态推导：
        // completed 且旧库无从判定 → 视作待确认（宁可慢一步也不误删）。
        await m.addColumn(recordings, recordings.triage);
        await m.addColumn(recordings, recordings.triageNote);
        await m.addColumn(recordings, recordings.trashedAtMs);
        await m.addColumn(recordings, recordings.trashRetentionDays);
        await m.addColumn(recordings, recordings.title);
        await customStatement(
          'UPDATE $recordingsTableName SET triage = ${TriageStatus.pending.index} '
          'WHERE status = ${ProcessingStatus.completed.index}',
        );
        echoLog('数据', '迁移 v2：新增任务三分类字段，已完成片段标记为待确认');
      }
      // drift 的 onUpgrade 只调用一次，from 是打开前的版本；用 `from < N`
      // 保证 v1 → vN 在一次升级里顺序走完每一步。
      if (from < 3 && to >= 3) {
        // v3：应用配置键值表（密钥、模型档位、监听/首启标记统一进 SQLite）。
        await m.createTable(appConfigEntries);
        echoLog('数据', '迁移 v3：新建应用配置表 app_config');
      }
      if (from < 4 && to >= 4) {
        // v4：每周总结表（周总结与每日总结相互独立，week_start 主键）。
        await m.createTable(weeklySummaries);
        echoLog('数据', '迁移 v4：新建周总结表 weekly_summaries');
      }
      if (from < 5 && to >= 5) {
        // v5：密钥迁出 SQLite（LLM 供应商域，明文落 config/llm.json）。
        // 两段式迁移的第一段（库内）：把三个 secret.* 键原样搬进
        // migrated_secrets 中转表，再从 app_config 删除原键——写 JSON 文件
        // 不在迁移里做（文件 IO 依赖 EchoPaths，测试性与失败语义都不适合
        // 放在表迁移里），第二段由 app 装配层经 SecretCarryover 落盘后清空。
        //
        // 原子性与幂等：三条语句包进显式事务（drift 的 onUpgrade 回调本身
        // 不在事务里，进程在 INSERT 后 DELETE 前崩溃会让中转表留下部分数据、
        // 重启重跑迁移时 INSERT 撞主键 UNIQUE 异常导致库打不开）；
        // INSERT OR IGNORE 保证即使中转表已有同键残留（旧崩溃产物），重跑
        // 也只是跳过已搬运行，数据不丢、迁移可完成。
        await m.createTable(migratedSecrets);
        await transaction(() async {
          await customStatement(
            'INSERT OR IGNORE INTO migrated_secrets (id, value) '
            "SELECT key, value FROM app_config WHERE key LIKE 'secret.%'",
          );
          await customStatement("DELETE FROM app_config WHERE key LIKE 'secret.%'");
        });
        final moved = await customSelect('SELECT COUNT(*) AS n FROM migrated_secrets').getSingle();
        echoLog('数据', '迁移 v5：密钥搬入中转表 ${moved.read<int>('n')} 条，等待装配层落盘');
      }
      // 全文索引只在 onCreate 建过；旧库升级路径必须补建，否则 3 字以上
      // 查询会直接撞「no such table: utterances_fts」。
      final ftsWatch = Stopwatch()..start();
      try {
        await _createFts();
        EchoLog.debug('数据', '迁移中补建 FTS 索引完成（${ftsWatch.elapsedMilliseconds}ms）');
      } catch (error, stackTrace) {
        // FTS5/trigram 不可用时不阻断启动：检索层会回退 LIKE，用户仍可搜索。
        echoLogError('数据', '迁移中创建 FTS 索引失败，检索将回退 LIKE', error, stackTrace);
      }
      assert(to == 5, '未知的目标 schema 版本 $to，请补充迁移逻辑');
      echoLog('数据', '数据库迁移完成：v$from → v$to（耗时 ${watch.elapsedMilliseconds}ms）');
    },
    beforeOpen: (details) async {
      // SQLite 默认不启用外键，级联删除依赖此开关。
      await customStatement('PRAGMA foreign_keys = ON');
      // WAL 提升读写并发性能（内存库上无效果，也无副作用）。
      await customStatement('PRAGMA journal_mode = WAL');
      echoLog('数据', '数据库打开完成（schema v$schemaVersion，当前 v${details.versionNow}）');
    },
  );

  /// 创建全文索引虚表与同步触发器（幂等）。
  ///
  /// 采用 external content 模式：索引不冗余存储文字，重建成本低；
  /// 增删改通过三个触发器与 utterances 保持一致。
  Future<void> _createFts() async {
    await customStatement(
      'CREATE VIRTUAL TABLE IF NOT EXISTS $utterancesFtsName '
      "USING fts5(body, content='utterances', content_rowid='rowid', "
      "tokenize='trigram')",
    );
    await customStatement('''
CREATE TRIGGER IF NOT EXISTS utterances_fts_ai AFTER INSERT ON utterances BEGIN
  INSERT INTO $utterancesFtsName(rowid, body) VALUES (new.rowid, new.body);
END''');
    await customStatement('''
CREATE TRIGGER IF NOT EXISTS utterances_fts_ad AFTER DELETE ON utterances BEGIN
  INSERT INTO $utterancesFtsName($utterancesFtsName, rowid, body)
  VALUES ('delete', old.rowid, old.body);
END''');
    await customStatement('''
CREATE TRIGGER IF NOT EXISTS utterances_fts_au AFTER UPDATE OF body ON utterances BEGIN
  INSERT INTO $utterancesFtsName($utterancesFtsName, rowid, body)
  VALUES ('delete', old.rowid, old.body);
  INSERT INTO $utterancesFtsName(rowid, body) VALUES (new.rowid, new.body);
END''');
  }

  /// 全量重建全文索引（外部内容表变更但未走触发器时使用，如迁移后）。
  Future<void> rebuildFts() async {
    final watch = Stopwatch()..start();
    try {
      await customStatement(
        'INSERT INTO $utterancesFtsName($utterancesFtsName) '
        "VALUES ('rebuild')",
      );
      echoLog('数据', 'FTS 索引全量重建完成（耗时 ${watch.elapsedMilliseconds}ms）');
    } catch (error, stackTrace) {
      echoLogError('数据', 'FTS 索引全量重建失败', error, stackTrace);
      rethrow;
    }
  }

  /// 当前 SQLite 版本（测试 trigram 支持与诊断用）。
  Future<String> sqliteVersion() async {
    final row = await customSelect('SELECT sqlite_version() AS v').getSingle();
    final version = row.read<String>('v');
    EchoLog.debug('数据', 'SQLite 版本：$version');
    return version;
  }
}
