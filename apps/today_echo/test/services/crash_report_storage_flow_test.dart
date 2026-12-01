/// 文件存储 + 无 token 上报的整链路（临时数据根伪造 crashes 文件）。
library;

import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:today_echo/services/crash_report/crash_archive.dart';
import 'package:today_echo/services/crash_report/crash_report_service.dart';
import 'package:today_echo/services/crash_report/external_url_opener.dart';
import 'package:today_echo/services/crash_report/github_crash_issue_client.dart';

final class _NeverIssueClient implements CrashIssueClient {
  int calls = 0;

  @override
  Future<Uri> createIssue({
    required String token,
    required String title,
    required String body,
  }) async {
    calls++;
    throw const CrashIssueException('无 token 不应走自动上报');
  }

  @override
  Future<Uri> uploadArchive({
    required String token,
    required File archive,
    required String name,
  }) async {
    calls++;
    throw const CrashIssueException('无 token 不应走自动上报');
  }
}

final class _RecordingOpener implements ExternalUrlOpener {
  final opened = <String>[];

  @override
  Future<void> open(String url) async => opened.add(url);
}

CrashReport _report() => CrashReport(
  id: '20261201-101010-ab12',
  occurredAt: DateTime(2026, 12, 1, 10, 10),
  appVersion: '0.4.0-alpha.2',
  appBuild: '8',
  platform: 'macOS',
  osVersion: 'Version 14.0',
  errorType: 'StateError',
  message: '测试崩溃：api_key=value-x',
  stack: '#0 main',
  recentLogs: const ['[启动] 数据目录就绪'],
);

void main() {
  test('临时数据根伪造 crashes 文件：读取 pending → 无 token 降级复制并打开 GitHub', () async {
    final temp = await Directory.systemTemp.createTemp('echo_crash_flow');
    addTearDown(() => temp.delete(recursive: true));
    final paths = EchoPaths(Directory('${temp.path}/TodayEcho'));
    await paths.ensure();
    final store = FileCrashReportStore(paths);
    await store.save(_report());

    final pending = await store.oldestPending();
    expect(pending, isNotNull);
    expect(pending!.id, '20261201-101010-ab12');

    // 没有 config/report.json → 无 token。
    final config = ReportConfigRepository(paths);
    final client = _NeverIssueClient();
    final opener = _RecordingOpener();
    final copied = <String>[];
    final service = CrashReportService(
      loadConfig: config.load,
      client: client,
      opener: opener,
      archiveBuilder: CrashArchive(paths: paths, appVersion: 'test', platform: 'macOS'),
      openArchive: (_) async => true,
      copy: (text) async => copied.add(text),
    );

    final result = await service.submit(pending);

    expect(client.calls, 0);
    expect(result.kind, CrashSubmissionKind.manualFallback);
    expect(copied.single, endsWith('.zip'));
    expect(result.zipPath, copied.single);
    expect(opener.opened, isEmpty);

    await store.markDisplayed(pending.id);
    expect(await store.oldestPending(), isNull);
  });
}
