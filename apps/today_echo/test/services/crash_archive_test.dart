import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:today_echo/services/crash_report/crash_archive.dart';

void main() {
  test('打包报告、环境、日志与脱敏配置，不写入 token 原文', () async {
    final temp = await Directory.systemTemp.createTemp('echo_crash_zip');
    addTearDown(() => temp.delete(recursive: true));
    final paths = EchoPaths(Directory('${temp.path}/TodayEcho'));
    await paths.ensure();
    await paths.logs.create(recursive: true);
    await paths.appLogFile.writeAsString('line1 api_key=redactme\nline2 Bearer abc.def\n');
    await paths.nativeLogFile.writeAsString(
      '2026-12-01 10:09:59.000 [pid 42 tid 0x1] [10:09:59.000][启动] 数据目录就绪\n'
      '2026-12-01 10:09:59.100 [pid 42 tid 0x1] [native] SIGSEGV captured api_key=redactme\n',
    );
    await paths.reportConfigFile.parent.create(recursive: true);
    await paths.reportConfigFile.writeAsString(jsonEncode({'githubToken': 'mnk_supersecret'}));
    await paths.nativeCrashes.create(recursive: true);
    await File('${paths.nativeCrashes.path}/native-1764576000123-42.json').writeAsString(
      jsonEncode({'source': 'macos-signal', 'signalName': 'SIGSEGV', 'backtrace': '0x100'}),
    );

    final report = CrashReport(
      id: '20261201-101010-ab12',
      occurredAt: DateTime(2026, 12, 1, 10, 10),
      appVersion: '0.4.0-alpha.2',
      appBuild: '8',
      platform: 'macOS',
      osVersion: 'Version 14.0',
      errorType: 'StateError',
      message: 'boom api_key=redactme',
      stack: '#0 main',
      recentLogs: const ['[启动] Bearer abc.def'],
    );

    final zip = await CrashArchive(
      paths: paths,
      appVersion: '0.4.0-alpha.2 (8)',
      platform: 'macOS',
    ).build(report);

    expect(await zip.exists(), isTrue);
    final archive = ZipDecoder().decodeBytes(await zip.readAsBytes());
    final names = archive.files.map((f) => f.name).toSet();
    expect(
      names,
      containsAll([
        'report.json',
        'environment.txt',
        'notes.txt',
        'logs/app.log',
        'logs/legacy/native.log',
        'config/report.json',
        'native/native-1764576000123-42.json',
      ]),
    );

    String textOf(String name) =>
        utf8.decode(archive.files.firstWhere((f) => f.name == name).content);
    expect(textOf('report.json'), isNot(contains('redactme')));
    expect(textOf('logs/app.log'), isNot(contains('redactme')));
    expect(textOf('logs/app.log'), isNot(contains('redactme2')));
    expect(textOf('logs/legacy/native.log'), contains('[启动] 数据目录就绪'));
    expect(textOf('logs/legacy/native.log'), contains('SIGSEGV'));
    expect(textOf('logs/legacy/native.log'), isNot(contains('redactme')));
    expect(textOf('config/report.json'), isNot(contains('mnk_supersecret')));
    expect(textOf('config/report.json'), contains('githubTokenConfigured'));
    expect(textOf('native/native-1764576000123-42.json'), contains('SIGSEGV'));
  });

  test('outbox 只保留最新 20 个诊断包', () async {
    final temp = await Directory.systemTemp.createTemp('echo_crash_outbox');
    addTearDown(() => temp.delete(recursive: true));
    final paths = EchoPaths(Directory('${temp.path}/TodayEcho'));
    await paths.ensure();
    final outbox = Directory('${paths.crashes.path}/outbox');
    await outbox.create(recursive: true);
    for (var i = 0; i < 22; i++) {
      final file = File('${outbox.path}/old-$i.zip');
      await file.writeAsString('old-$i');
      await file.setLastModified(DateTime(2026, 1, 1).add(Duration(minutes: i)));
    }

    await CrashArchive(paths: paths, appVersion: '0.4.0 (21)', platform: 'macOS').build(
      CrashReport(
        id: '20261203-120000-abcd',
        occurredAt: DateTime(2026, 12, 3, 12),
        appVersion: '0.4.0',
        appBuild: '21',
        platform: 'macOS',
        osVersion: 'macOS 27',
        errorType: 'StateError',
        message: 'boom',
        stack: '#0 main',
      ),
    );

    final zips = outbox
        .listSync()
        .whereType<File>()
        .where((file) => file.path.endsWith('.zip'))
        .toList();
    expect(zips, hasLength(CrashArchive.maxOutboxArchives));
  });
}
