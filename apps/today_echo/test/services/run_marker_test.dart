/// 异常退出 marker：旧 marker 生成 AbnormalExit 报告、与原生崩溃去重、
/// 正常清理后不再误报。
library;

import 'dart:convert';
import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:today_echo/services/crash_report/run_marker.dart';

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
  late _MemoryStore store;
  late RunMarker marker;
  final setCalls = <String>[];
  var clearCalls = 0;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('echo_run_marker');
    paths = EchoPaths(Directory('${temp.path}/TodayEcho'));
    await paths.ensure();
    store = _MemoryStore();
    setCalls.clear();
    clearCalls = 0;
    marker = RunMarker(
      paths: paths,
      store: store,
      appVersion: '0.4.0-alpha.6',
      appBuild: '12',
      now: () => DateTime(2026, 12, 1, 9, 30),
      nativeSetMarker: (path) async => setCalls.add(path),
      nativeClearMarker: () async => clearCalls++,
    );
  });

  tearDown(() async {
    if (await temp.exists()) await temp.delete(recursive: true);
  });

  test('无旧 marker：不生成报告，写入当前进程 marker', () async {
    await marker.recoverAndMark();

    expect(store.saved, isEmpty);
    final file = paths.runMarkerFile;
    expect(await file.exists(), isTrue);
    final raw = jsonDecode(await file.readAsString()) as Map<String, Object?>;
    expect(raw['pid'], pid);
    expect(raw['startedAt'], DateTime(2026, 12, 1, 9, 30).toIso8601String());
    expect(raw['version'], '0.4.0-alpha.6');
    expect(raw['build'], '12');
    expect(setCalls, [file.path]);
  });

  test('有旧 marker：生成 AbnormalExit 报告，recentLogs 带现场', () async {
    await paths.nativeLogFile.writeAsString(
      [
        '2026-12-01 09:00:00.000 [pid 4242 tid 0x123] [09:00:00.000][启动] 数据目录就绪',
        '[09:00:00.100][启动] 设置加载完成',
        '[09:00:00.200][启动] 装配完成',
      ].join('\n'),
    );
    await paths.runMarkerFile.writeAsString(
      jsonEncode({
        'pid': 4242,
        'startedAt': DateTime(2026, 11, 30, 8).toIso8601String(),
        'version': '0.4.0-alpha.5',
        'build': '11',
      }),
    );

    await marker.recoverAndMark();

    final report = store.saved.single;
    expect(report.errorType, 'AbnormalExit');
    expect(report.message, '上次没有正常退出（可能是闪退或被系统终止）');
    expect(report.platform, 'macOS');
    expect(report.stack, isEmpty);
    expect(report.appVersion, '0.4.0-alpha.5');
    expect(report.appBuild, '11');
    expect(report.occurredAt, DateTime(2026, 11, 30, 8));
    expect(report.recentLogs, hasLength(3));
    expect(report.recentLogs.last, contains('装配完成'));

    // 旧 marker 被替换成当前进程。
    final raw = jsonDecode(await paths.runMarkerFile.readAsString()) as Map<String, Object?>;
    expect(raw['pid'], pid);
    expect(raw['version'], '0.4.0-alpha.6');
  });

  test('已有 native-*.json：不生成 generic 报告，等原生扫描器导入', () async {
    await paths.runMarkerFile.writeAsString(
      jsonEncode({'startedAt': DateTime(2026, 11, 30, 8).toIso8601String()}),
    );
    await File('${paths.nativeCrashes.path}/native-1796121808168-20066.json')
        .writeAsString('{"source":"macos-signal"}');

    await marker.recoverAndMark();

    expect(store.saved, isEmpty, reason: '同一次崩溃不能既有 native 又有 generic');
    expect(await paths.runMarkerFile.exists(), isTrue, reason: '当前进程 marker 仍要写');
    final raw = jsonDecode(await paths.runMarkerFile.readAsString()) as Map<String, Object?>;
    expect(raw['pid'], pid);
  });

  test('本轮已导入 native 崩溃（原文件已删）：仍不生成 generic 报告', () async {
    await paths.runMarkerFile.writeAsString(
      jsonEncode({'startedAt': DateTime(2026, 11, 30, 8).toIso8601String()}),
    );

    await marker.recoverAndMark(nativeCrashImported: true);

    expect(store.saved, isEmpty, reason: 'scan 已导入并删掉 native 文件，不能再补一条 generic');
    expect(await paths.runMarkerFile.exists(), isTrue);
  });

  test('清理后再次启动不再生成报告', () async {
    await marker.recoverAndMark();
    await marker.clear();

    expect(await paths.runMarkerFile.exists(), isFalse);
    expect(clearCalls, 1);

    await marker.recoverAndMark();
    expect(store.saved, isEmpty);
    expect(await paths.runMarkerFile.exists(), isTrue);
  });

  test('旧 marker 落库失败：保留原文件并返回，不覆盖现场', () async {
    final old = jsonEncode({
      'startedAt': DateTime(2026, 11, 30, 8).toIso8601String(),
      'version': '0.4.0-alpha.5',
    });
    await paths.runMarkerFile.writeAsString(old);
    final failing = RunMarker(
      paths: paths,
      store: _MemoryStore(failSave: true),
      appVersion: '0.4.0-alpha.6',
      appBuild: '12',
      now: () => DateTime(2026, 12, 1, 9, 30),
      nativeSetMarker: (path) async => setCalls.add(path),
      nativeClearMarker: () async {},
    );

    await failing.recoverAndMark();

    expect(await paths.runMarkerFile.readAsString(), old);
    expect(setCalls, isEmpty);
  });
}
