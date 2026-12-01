import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart' show CrashReportConfig;
import 'package:flutter_test/flutter_test.dart';
import 'package:today_echo/services/crash_report/crash_report_service.dart';
import 'package:today_echo/services/crash_report/external_url_opener.dart';
import 'package:today_echo/services/crash_report/github_crash_issue_client.dart';

final class _FakeClient implements CrashIssueClient {
  _FakeClient({this.error});

  final Object? error;
  int calls = 0;
  String? token;
  String? title;
  String? body;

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
    final error = this.error;
    if (error != null) throw error;
    return Uri.parse('https://github.com/owner/repo/issues/42');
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

void main() {
  test('无 token：不调 GitHub，复制正文并打开新建 issue 页面', () async {
    final client = _FakeClient();
    final opener = _FakeOpener();
    final copied = <String>[];
    final service = CrashReportService(
      loadConfig: () async => const CrashReportConfig(),
      client: client,
      opener: opener,
      copy: (text) async => copied.add(text),
      now: () => DateTime(2026, 12, 2, 9),
    );

    final result = await service.submit(_report(message: 'api_key=value-x'));

    expect(result.kind, CrashSubmissionKind.manualFallback);
    expect(client.calls, 0);
    expect(copied, hasLength(1));
    expect(copied.single, isNot(contains('value-x')));
    expect(copied.single, contains('## 发生了什么'));
    expect(opener.opened.single, contains('github.com'));
    expect(opener.opened.single, contains('/issues/new'));
    expect(result.copied, isTrue);
    expect(result.opened, isTrue);
  });

  test('有 token：直接创建 issue，返回链接，不走剪贴板/浏览器', () async {
    final client = _FakeClient();
    final opener = _FakeOpener();
    final copied = <String>[];
    final service = CrashReportService(
      loadConfig: () async => const CrashReportConfig(
        githubToken:
            'fake'
            '-token',
      ),
      client: client,
      opener: opener,
      copy: (text) async => copied.add(text),
    );

    final result = await service.submit(_report());

    expect(result.kind, CrashSubmissionKind.issueCreated);
    expect(result.issueUrl.toString(), 'https://github.com/owner/repo/issues/42');
    expect(client.calls, 1);
    expect(
      client.token,
      'fake'
      '-token',
    );
    expect(client.title, startsWith('[崩溃] v0.4.0-alpha.2 macOS'));
    expect(copied, isEmpty);
    expect(opener.opened, isEmpty);
  });

  test('有 token 但网络失败：降级复制 + 打开页面，只返回一次失败提示', () async {
    final client = _FakeClient(error: const CrashIssueException('无法连接 GitHub'));
    final opener = _FakeOpener();
    final copied = <String>[];
    final service = CrashReportService(
      loadConfig: () async => const CrashReportConfig(
        githubToken:
            'fake'
            '-token',
      ),
      client: client,
      opener: opener,
      copy: (text) async => copied.add(text),
    );

    final result = await service.submit(_report());

    expect(result.kind, CrashSubmissionKind.manualFallback);
    expect(client.calls, 1);
    expect(copied, hasLength(1));
    expect(opener.opened, hasLength(1));
    expect(result.copied, isTrue);
  });

  test('复制失败 / 打开失败也返回手动结果，由 UI 给一次失败提示', () async {
    final service = CrashReportService(
      loadConfig: () async => const CrashReportConfig(),
      client: _FakeClient(),
      opener: _ThrowingOpener(),
      copy: (_) async => throw StateError('clipboard unavailable'),
    );

    final result = await service.submit(_report());

    expect(result.kind, CrashSubmissionKind.manualFallback);
    expect(result.copied, isFalse);
    expect(result.opened, isFalse);
  });
}

final class _ThrowingOpener implements ExternalUrlOpener {
  @override
  Future<void> open(String url) async => throw StateError('no browser');
}
