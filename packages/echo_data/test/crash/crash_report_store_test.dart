import 'dart:convert';
import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';
import 'package:flutter_test/flutter_test.dart';

CrashReport _report({
  String id = '20261201-101010-ab12',
  DateTime? occurredAt,
  String message = 'boom',
}) => CrashReport(
  id: id,
  occurredAt: occurredAt ?? DateTime(2026, 12, 1, 10, 10, 10),
  appVersion: '0.4.0-alpha.2',
  appBuild: '8',
  platform: 'macOS',
  osVersion: 'Version 14.0',
  errorType: 'StateError',
  message: message,
  stack: '#0 main',
  recentLogs: const ['[启动] 数据目录就绪'],
);

void main() {
  late Directory temp;
  late EchoPaths paths;
  late FileCrashReportStore store;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('echo_crash_store');
    paths = EchoPaths(Directory('${temp.path}/TodayEcho'));
    await paths.ensure();
    store = FileCrashReportStore(paths);
  });

  tearDown(() => temp.delete(recursive: true));

  test('落盘到 crashes/<时间戳>-<短id>.json，并在写盘前脱敏', () async {
    await store.save(_report(message: 'api_key=value-a Bearer token-b'));

    final file = File('${paths.crashes.path}/20261201-101010-ab12.json');
    expect(file.existsSync(), isTrue);
    final raw = await file.readAsString();
    expect(raw, isNot(contains('value-a')));
    expect(raw, isNot(contains('token-b')));
    expect(raw, contains('***'));
    expect(raw, contains('"displayed":false'));

    final decoded = jsonDecode(raw) as Map<String, Object?>;
    expect(decoded['appVersion'], '0.4.0-alpha.2');
    expect(decoded['platform'], 'macOS');
  });

  test('读取按发生时间升序，oldestPending 取最早未展示', () async {
    await store.save(_report(id: '20261201-120000-bbbb', occurredAt: DateTime(2026, 12, 1, 12)));
    await store.save(_report(id: '20261201-100000-aaaa', occurredAt: DateTime(2026, 12, 1, 10)));
    await store.save(_report(id: '20261201-110000-cccc', occurredAt: DateTime(2026, 12, 1, 11)));

    final all = await store.loadAll();
    expect(all.map((r) => r.id), [
      '20261201-100000-aaaa',
      '20261201-110000-cccc',
      '20261201-120000-bbbb',
    ]);
    expect((await store.oldestPending())!.id, '20261201-100000-aaaa');
  });

  test('markDisplayed 之后不再算 pending，重启读取仍保持', () async {
    await store.save(_report());
    await store.markDisplayed('20261201-101010-ab12');

    expect(await store.oldestPending(), isNull);
    final reopened = FileCrashReportStore(paths);
    final all = await reopened.loadAll();
    expect(all.single.displayed, isTrue);
  });

  test('坏 JSON 与缺 id 的文件被跳过，不影响其它报告', () async {
    await File('${paths.crashes.path}/broken.json').writeAsString('{not json');
    await File('${paths.crashes.path}/no-id.json').writeAsString('{"message":"x"}');
    await store.save(_report());

    final all = await store.loadAll();
    expect(all, hasLength(1));
    expect(all.single.id, '20261201-101010-ab12');
  });

  test('旧报告标记展示只改目标文件', () async {
    await store.save(_report(id: '20261201-100000-aaaa', occurredAt: DateTime(2026, 12, 1, 10)));
    await store.save(_report(id: '20261201-110000-bbbb', occurredAt: DateTime(2026, 12, 1, 11)));
    await store.markDisplayed('20261201-100000-aaaa');

    final all = await store.loadAll();
    expect(all[0].displayed, isTrue);
    expect(all[1].displayed, isFalse);
    expect((await store.oldestPending())!.id, '20261201-110000-bbbb');
  });

  test('超过 20 条只清最旧的已展示报告，未展示全部保留', () async {
    for (var i = 0; i < 25; i++) {
      await store.save(
        _report(
          id: '20261101-0000${i.toString().padLeft(2, '0')}-aaaa',
          occurredAt: DateTime(2026, 11, 1, 0, i),
        ).copyWith(displayed: true),
      );
    }
    await store.save(_report(id: '20261201-120000-cccc', occurredAt: DateTime(2026, 12, 1, 12)));
    await store.save(_report(id: '20261201-130000-dddd', occurredAt: DateTime(2026, 12, 1, 13)));

    final all = await store.loadAll();
    expect(all, hasLength(FileCrashReportStore.maxStoredReports));
    expect(all.where((report) => !report.displayed), hasLength(2));
    expect(await store.oldestPending(), isNotNull);
  });
}
