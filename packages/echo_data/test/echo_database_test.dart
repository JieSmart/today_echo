/// 数据库层测试：SQLite/trigram 支持、PRAGMA 行为、WAL、级联删除。
library;

import 'dart:io';

import 'package:drift/native.dart';
import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';
import 'package:flutter_test/flutter_test.dart';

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
}
