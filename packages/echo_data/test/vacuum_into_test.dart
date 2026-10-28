/// `VACUUM INTO` 快照验证：数据迁移用它对打开中的库做一致性快照。
///
/// 用真实 drift 库实证三件事：绑定参数语法可用（`VACUUM INTO ?`）、产物
/// 带 SQLite 文件头、快照文件可再打开并读到原数据。
library;

import 'dart:io';

import 'package:drift/native.dart';
import 'package:echo_data/echo_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory temp;
  late EchoDatabase db;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('vacuum_into_test');
    db = EchoDatabase(NativeDatabase(File('${temp.path}/source.sqlite')));
    addTearDown(() async {
      await db.close();
      await temp.delete(recursive: true);
    });
  });

  test('VACUUM INTO 绑定参数：产物有效且可再打开读到原数据', () async {
    // 写入一行真实数据，快照后应能在产物里读到。
    await db
        .into(db.appConfigEntries)
        .insert(AppConfigEntriesCompanion.insert(key: 'probe', value: 'vacuum-ok'));

    final target = File('${temp.path}/out/echo.sqlite');
    await target.parent.create(recursive: true);
    await db.customStatement('VACUUM INTO ?', [target.path]);

    expect(target.existsSync(), isTrue, reason: '快照文件应已生成');
    final header = target.openSync().readSync(16);
    expect(String.fromCharCodes(header), 'SQLite format 3\x00');

    // 快照能作为独立库再打开，且数据完整（主连接保持打开也没关系——
    // 迁移场景正是对打开中的库做快照）。
    final snapshot = EchoDatabase(NativeDatabase(target));
    addTearDown(snapshot.close);
    final query = snapshot.select(snapshot.appConfigEntries)..where((t) => t.key.equals('probe'));
    final row = await query.getSingleOrNull();
    expect(row?.value, 'vacuum-ok');
  });

  test('快照目标路径不可写 → 抛错（迁移侧包装为失败，指针不写）', () async {
    final badTarget = File('${temp.path}/no-such-dir/out.sqlite');
    await expectLater(
      db.customStatement('VACUUM INTO ?', [badTarget.path]),
      throwsA(isA<Exception>()),
    );
  });
}
