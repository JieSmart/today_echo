/// 原生崩溃导入：JSON 解析成 CrashReport、落库成功才删原文件、失败保留。
library;

import 'dart:convert';
import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:today_echo/services/crash_report/native_crash_scanner.dart';

final class _MemoryStore implements CrashReportStore {
  _MemoryStore({this.failSave = false});

  final bool failSave;
  final saved = <CrashReport>[];

  @override
  Future<void> save(CrashReport report) async {
    if (failSave) throw StateError('disk full');
    saved.add(report);
  }

  @override
  Future<List<CrashReport>> loadAll() async => List.unmodifiable(saved);

  @override
  Future<CrashReport?> oldestPending() async {
    for (final report in saved) {
      if (!report.displayed) return report;
    }
    return null;
  }

  @override
  Future<void> markDisplayed(String id) async {}
}

void main() {
  late Directory temp;
  late EchoPaths paths;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('echo_native_crash');
    paths = EchoPaths(Directory('${temp.path}/TodayEcho'));
    await paths.ensure();
  });

  tearDown(() async {
    if (await temp.exists()) await temp.delete(recursive: true);
  });

  test('macOS 信号 JSON → NativeCrash 报告；导入成功后删除原文件', () async {
    final file = File('${paths.nativeCrashes.path}/native-1764576000123-4242.json');
    await file.writeAsString(
      jsonEncode({
        'source': 'macos-signal',
        'timestamp': 1764576000123,
        'signal': 11,
        'signalName': 'SIGSEGV',
        'pid': 4242,
        'executable': '/Applications/today_echo.app/Contents/MacOS/today_echo',
        'backtrace': '0x100 0x200 0x300',
      }),
    );
    final store = _MemoryStore();
    final scanner = NativeCrashScanner(
      paths: paths,
      store: store,
      appVersion: '0.4.0-alpha.3',
      appBuild: '9',
      platform: 'macOS',
    );

    final imported = await scanner.scan();

    expect(imported, 1);
    expect(await file.exists(), isFalse, reason: '成功导入后应删除原生文件');
    final report = store.saved.single;
    expect(report.errorType, CrashReport.nativeCrashErrorType);
    expect(report.message, contains('SIGSEGV'));
    expect(report.message, contains('11'));
    expect(report.stack, contains('0x100'));
    expect(report.stack, contains('pid: 4242'));
    expect(report.appVersion, '0.4.0-alpha.3');
    expect(report.platform, 'macOS');
    expect(report.id, 'native-1764576000123-4242');
  });

  test('原生崩溃报告带 native.log 尾部现场，且按注入读取', () async {
    await paths.nativeLogFile.writeAsString(
      [
        '2026-12-01 09:59:59.000 [pid 4242 tid 0x1] [09:59:59.000][启动] 数据目录就绪',
        '2026-12-01 09:59:59.100 [pid 4242 tid 0x1] [09:59:59.100][录音] 开始监听',
      ].join('\n'),
    );
    final file = File('${paths.nativeCrashes.path}/native-1764576000123-4242.json');
    await file.writeAsString(jsonEncode({'source': 'macos-signal', 'signalName': 'SIGSEGV'}));
    final store = _MemoryStore();

    await NativeCrashScanner(
      paths: paths,
      store: store,
      appVersion: 'v',
      appBuild: '1',
      readRecentLogs: () => LogTailReader.readTail(paths.nativeLogFile, maxLines: 200),
    ).scan();

    expect(store.saved.single.recentLogs, hasLength(2));
    expect(store.saved.single.recentLogs.last, contains('开始监听'));
  });

  test('真实 macOS SIGSEGV 产物 fixture → NativeCrash；文件名无尾部分隔符', () async {
    // fixture 由本机编译 NativeCrashReporter.c 后 raise(SIGSEGV) 生成，
    // 仅把 executable 脱敏为安装路径。它保证 scanner 吃的是原生 handler
    // 真正写出的 JSON（字段顺序/转义/backtrace 格式），不是手写近似。
    final fixture = File('test/fixtures/native/native-1796121808168-20066.json');
    final name = fixture.uri.pathSegments.last;
    expect(
      name,
      matches(RegExp(r'^native-\d+-\d+\.json$')),
      reason: '生产文件名必须是 native-<毫秒>-<pid>.json，不能多出尾部 -',
    );
    final file = await fixture.copy('${paths.nativeCrashes.path}/$name');
    final store = _MemoryStore();
    final scanner = NativeCrashScanner(
      paths: paths,
      store: store,
      appVersion: '0.4.0-alpha.3',
      appBuild: '9',
      platform: 'macOS',
      now: () => DateTime(2026, 12, 1),
    );

    expect(await scanner.scan(), 1);
    expect(await file.exists(), isFalse);
    final report = store.saved.single;
    expect(report.errorType, CrashReport.nativeCrashErrorType);
    expect(report.id, 'native-1796121808168-20066');
    expect(report.message, contains('SIGSEGV (11)'));
    expect(report.stack, contains('pid: 20066'));
    expect(
      report.stack,
      contains('executable: /Applications/TodayEcho.app/Contents/MacOS/today_echo'),
    );
    expect(report.stack, contains('0x10492caf4'));
    expect(report.occurredAt, DateTime.fromMillisecondsSinceEpoch(1796121808168));
  });

  test('Android Java 异常 JSON → 报告 message 含异常类与消息', () async {
    final file = File('${paths.nativeCrashes.path}/native-1764576000456-7.json');
    await file.writeAsString(
      jsonEncode({
        'source': 'android-java',
        'timestamp': 1764576000456,
        'thread': 'main',
        'exception': 'java.lang.IllegalStateException',
        'message': 'boom',
        'pid': 7,
        'executable': '/data/app/base.apk',
        'backtrace': 'java.lang.IllegalStateException: boom\n\tat a.b(C.java:1)',
      }),
    );
    final store = _MemoryStore();
    final scanner = NativeCrashScanner(
      paths: paths,
      store: store,
      appVersion: '0.4.0-alpha.3',
      appBuild: '9',
      platform: 'Android',
    );

    expect(await scanner.scan(), 1);
    final report = store.saved.single;
    expect(report.errorType, CrashReport.nativeCrashErrorType);
    expect(report.message, contains('java.lang.IllegalStateException'));
    expect(report.message, contains('boom'));
    expect(report.stack, contains('at a.b'));
    expect(report.platform, 'Android');
  });

  test('坏 JSON 保留原文件且不落库', () async {
    final bad = File('${paths.nativeCrashes.path}/native-1-2.json');
    await bad.writeAsString('{not json');
    final store = _MemoryStore();

    final imported = await NativeCrashScanner(
      paths: paths,
      store: store,
      appVersion: 'v',
      appBuild: '1',
    ).scan();

    expect(imported, 0);
    expect(store.saved, isEmpty);
    expect(await bad.exists(), isTrue, reason: '解析失败不能删文件');
  });

  test('落库失败保留原文件，下次启动可重试', () async {
    final file = File('${paths.nativeCrashes.path}/native-1-2.json');
    await file.writeAsString(jsonEncode({'timestamp': 1764576000000, 'signalName': 'SIGABRT'}));
    final store = _MemoryStore(failSave: true);

    final imported = await NativeCrashScanner(
      paths: paths,
      store: store,
      appVersion: 'v',
      appBuild: '1',
    ).scan();

    expect(imported, 0);
    expect(await file.exists(), isTrue);
  });

  test('只扫描 native-*.json，不碰目录内其他文件', () async {
    final other = File('${paths.nativeCrashes.path}/notes.txt');
    await other.writeAsString('keep me');
    final store = _MemoryStore();

    expect(
      await NativeCrashScanner(paths: paths, store: store, appVersion: 'v', appBuild: '1').scan(),
      0,
    );
    expect(await other.exists(), isTrue);
  });
}
