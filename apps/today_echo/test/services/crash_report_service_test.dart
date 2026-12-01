import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart' show CrashReportConfig;
import 'package:flutter_test/flutter_test.dart';
import 'package:today_echo/services/crash_report/crash_archive.dart';
import 'package:today_echo/services/crash_report/crash_report_service.dart';
import 'package:today_echo/services/crash_report/external_url_opener.dart';
import 'package:today_echo/services/crash_report/github_crash_issue_client.dart';

final class _FakeClient implements CrashIssueClient {
  _FakeClient({this.uploadError});

  final Object? uploadError;
  int calls = 0;
  int uploads = 0;
  String? token;
  String? title;
  String? body;
  String? uploadedName;

  @override
  Future<Uri> createIssue({
    required String token,
    required String title,
    required String body,
  }) async {
    calls++;
    this.token = token;
    this.title = title;
    this.body = body;
    return Uri.parse('https://github.com/owner/repo/issues/42');
  }

  @override
  Future<Uri> uploadArchive({
    required String token,
    required File archive,
    required String name,
  }) async {
    uploads++;
    uploadedName = name;
    final error = uploadError;
    if (error != null) throw error;
    return Uri.parse('https://github.com/owner/repo/releases/download/crash-reports/$name');
  }
}

final class _FakeArchive implements CrashArchiveBuilder {
  late final File _file = File('${Directory.systemTemp.path}/today-echo-test-crash.zip');

  @override
  Future<File> build(CrashReport report) async {
    await _file.writeAsBytes(const [
      80,
      75,
      5,
      6,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
    ]);
    return _file;
  }
}

final class _FakeOpener implements ExternalUrlOpener {
  final opened = <String>[];

  @override
  Future<void> open(String url) async => opened.add(url);
}

CrashReport _report({String message = 'boom'}) => CrashReport(
  id: '20261201-101010-ab12',
  occurredAt: DateTime(2026, 12, 1, 10, 10),
  appVersion: '0.4.0-alpha.2',
  appBuild: '8',
  platform: 'macOS',
  osVersion: 'Version 14.0',
  errorType: 'StateError',
  message: message,
  stack: '#0 main',
);

CrashReportService _service({
  required CrashIssueClient client,
  CrashReportConfig config = const CrashReportConfig(),
  ExternalUrlOpener? opener,
  CrashClipboardWriter? copy,
  CrashArchiveOpener? openArchive,
}) => CrashReportService(
  loadConfig: () async => config,
  client: client,
  opener: opener ?? _FakeOpener(),
  archiveBuilder: _FakeArchive(),
  openArchive: openArchive ?? (_) async => true,
  copy: copy ?? (_) async {},
  now: () => DateTime(2026, 12, 2, 9),
);

void main() {
  test('无 token：生成 zip，复制路径并打开所在位置，不调用 GitHub', () async {
    final client = _FakeClient();
    final openedPaths = <String>[];
    final copied = <String>[];
    final service = _service(
      client: client,
      copy: (text) async => copied.add(text),
      openArchive: (path) async {
        openedPaths.add(path);
        return true;
      },
    );

    final result = await service.submit(_report(message: 'api_key=value-x'));

    expect(result.kind, CrashSubmissionKind.manualFallback);
    expect(result.zipPath, endsWith('.zip'));
    expect(client.calls, 0);
    expect(client.uploads, 0);
    expect(copied.single, result.zipPath);
    expect(openedPaths.single, result.zipPath);
    expect(result.copied, isTrue);
    expect(result.opened, isTrue);
  });

  test('有 token：先上传 zip，再创建 issue，正文带附件链接', () async {
    final client = _FakeClient();
    final copied = <String>[];
    final service = _service(
      client: client,
      config: const CrashReportConfig(githubToken: 'fake-token'),
      copy: (text) async => copied.add(text),
    );

    final result = await service.submit(_report());

    expect(result.kind, CrashSubmissionKind.issueCreated);
    expect(result.issueUrl.toString(), 'https://github.com/owner/repo/issues/42');
    expect(result.assetUrl.toString(), contains('/releases/download/crash-reports/'));
    expect(client.uploads, 1);
    expect(client.calls, 1);
    expect(client.body, contains('### 附件'));
    expect(client.body, contains(result.assetUrl.toString()));
    expect(copied, isEmpty);
  });

  test('有 token 但上传失败：降级本地 zip，不建 issue', () async {
    final client = _FakeClient(uploadError: const CrashIssueException('无法连接 GitHub'));
    final openedPaths = <String>[];
    final service = _service(
      client: client,
      config: const CrashReportConfig(githubToken: 'fake-token'),
      openArchive: (path) async {
        openedPaths.add(path);
        return true;
      },
    );

    final result = await service.submit(_report());

    expect(result.kind, CrashSubmissionKind.manualFallback);
    expect(client.uploads, 1);
    expect(client.calls, 0);
    expect(result.zipPath, isNotNull);
    expect(openedPaths, hasLength(1));
  });

  test('复制失败 / 打开失败也返回本地压缩包结果', () async {
    final service = _service(
      client: _FakeClient(),
      copy: (_) async => throw StateError('clipboard unavailable'),
      openArchive: (_) async => false,
    );

    final result = await service.submit(_report());

    expect(result.kind, CrashSubmissionKind.manualFallback);
    expect(result.zipPath, isNotNull);
    expect(result.copied, isFalse);
    expect(result.opened, isFalse);
  });
}
