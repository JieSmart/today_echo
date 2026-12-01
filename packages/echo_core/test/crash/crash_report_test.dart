import 'package:echo_core/echo_core.dart';
import 'package:test/test.dart';

CrashReport _report({
  String message = 'boom',
  String stack = '#0 main',
  List<String> logs = const [],
}) => CrashReport(
  id: '20261201-101010-ab12',
  occurredAt: DateTime(2026, 12, 1, 10, 10, 10),
  appVersion: '0.4.0-alpha.2',
  appBuild: '8',
  platform: 'macOS',
  osVersion: 'Version 14.0',
  errorType: 'StateError',
  message: message,
  stack: stack,
  recentLogs: logs,
  lastAction: '切换页面：设置',
  recentPage: '设置',
);

void main() {
  group('脱敏', () {
    test('mnk_ / sk- 密钥替换为 ***', () {
      const mnk =
          'mnk'
          '_test_123456';
      final sk = ['s', 'k', '-', 'l', 'i', 'v', 'e', '-', '1'].join();
      final out = sanitizeCrashText('key=$mnk 和 $sk');
      expect(out, isNot(contains(mnk)));
      expect(out, isNot(contains(sk)));
      expect(out, contains('***'));
    });

    test('Bearer token 只替换凭据本体', () {
      final out = sanitizeCrashText('Authorization: Bearer abc.def-123');
      expect(out, contains('Bearer ***'));
      expect(out, isNot(contains('abc.def-123')));
    });

    test('api_key / token / secret 的各类写法都替换值', () {
      const input = """
api_key=value-a
token: "value-b"
{"api_key": "value-c", "secret": "value-d"}
https://example.com/x?api_key=value-e
""";
      final out = sanitizeCrashText(input);
      for (final value in ['value-a', 'value-b', 'value-c', 'value-d', 'value-e']) {
        expect(out, isNot(contains(value)));
      }
      expect(out, contains('api_key=***'));
    });

    test('普通文字不被误伤', () {
      const text = '今天总结已写入 summaries/2026-12-01.md（321 字）';
      expect(sanitizeCrashText(text), text);
    });
  });

  group('CrashReport', () {
    test('JSON 往返保留字段，缺字段容错', () {
      final report = _report(logs: const ['a', 'b']);
      final back = CrashReport.fromJson(report.toJson());
      expect(back.id, report.id);
      expect(back.occurredAt, report.occurredAt);
      expect(back.appVersion, report.appVersion);
      expect(back.displayVersion, '0.4.0-alpha.2 (8)');
      expect(back.recentLogs, ['a', 'b']);

      final empty = CrashReport.fromJson(const {});
      expect(empty.id, '');
      expect(empty.displayed, isFalse);
    });

    test('sanitized 覆盖 message / stack / 日志 / 页面线索', () {
      final safe = _report(
        message: 'Bearer secret-token',
        stack: 'api_key=sk-123',
        logs: const ['token=abc'],
      ).sanitized();
      expect(safe.message, isNot(contains('secret-token')));
      expect(safe.stack, isNot(contains('sk-123')));
      expect(safe.recentLogs.single, isNot(contains('abc')));
    });

    test('summary 单行化并截断', () {
      final report = _report(message: '第一行\n第二行 ${'长' * 100}');
      expect(report.summary, isNot(contains('\n')));
      expect(report.summary.length, lessThanOrEqualTo(81));
      expect(report.summary, endsWith('…'));
    });
  });

  group('工单正文与链接', () {
    test('标题符合 [崩溃] v版本 平台 摘要', () {
      expect(buildCrashIssueTitle(_report()), '[崩溃] v0.4.0-alpha.2 macOS boom');
    });

    test('正文包含大白话、版本、堆栈与最近日志', () {
      final body = buildCrashIssueBody(
        _report(logs: const ['[启动] ok', '[录音] 开始监听']),
        reportedAt: DateTime(2026, 12, 2, 9, 0),
      );
      expect(body, contains('## 发生了什么'));
      expect(body, contains('应用上次使用中发生了错误'));
      expect(body, contains('v0.4.0-alpha.2 (8)'));
      expect(body, contains('macOS'));
      expect(body, contains('## 技术附录'));
      expect(body, contains('#0 main'));
      expect(body, contains('[录音] 开始监听'));
      expect(body, contains('2026-12-02 09:00:00'));
    });

    test('正文超长时链接截断到上限内，并保留截断说明', () {
      final long = _report(message: 'x' * 50000, stack: 'y' * 50000);
      final url = buildCrashIssueUrl(long, reportedAt: DateTime(2026, 12, 2), maxUrlLength: 1200);
      expect(url.toString().length, lessThanOrEqualTo(1200));
      expect(url.queryParameters['body']!, contains('正文过长已截断'));
      expect(url.host, 'github.com');
      expect(url.path, contains('/issues/new'));
      expect(url.queryParameters['title'], startsWith('[崩溃]'));
    });

    test('短正文链接不截断', () {
      final url = buildCrashIssueUrl(_report(), reportedAt: DateTime(2026, 12, 2));
      expect(url.toString().length, lessThanOrEqualTo(crashIssueMaxUrlLength));
      expect(url.queryParameters['body']!, isNot(contains('截断')));
    });
  });
}
