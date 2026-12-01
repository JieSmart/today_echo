/// 崩溃上报动作：有 token 走 GitHub API，没有 token / 网络失败降级为
/// 「复制正文 + 打开 GitHub 新建 issue 页面」。
library;

import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart' show CrashReportConfig;
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

import 'external_url_opener.dart';
import 'github_crash_issue_client.dart';

enum CrashSubmissionKind { issueCreated, manualFallback }

final class CrashSubmissionResult {
  const CrashSubmissionResult.issueCreated(this.issueUrl)
    : kind = CrashSubmissionKind.issueCreated,
      manualUrl = null,
      copied = false,
      opened = false;

  const CrashSubmissionResult.manual({
    required this.manualUrl,
    required this.copied,
    required this.opened,
  }) : kind = CrashSubmissionKind.manualFallback,
       issueUrl = null;

  final CrashSubmissionKind kind;
  final Uri? issueUrl;
  final Uri? manualUrl;
  final bool copied;
  final bool opened;
}

abstract interface class CrashReportSubmitter {
  Future<CrashSubmissionResult> submit(CrashReport report);
}

typedef CrashReportConfigLoader = Future<CrashReportConfig> Function();
typedef CrashClipboardWriter = Future<void> Function(String text);

final class CrashReportService implements CrashReportSubmitter {
  CrashReportService({
    required this.loadConfig,
    required this.client,
    required this.opener,
    CrashClipboardWriter? copy,
    DateTime Function()? now,
  }) : _copy = copy ?? _clipboardCopy,
       _now = now ?? DateTime.now;

  final CrashReportConfigLoader loadConfig;
  final CrashIssueClient client;
  final ExternalUrlOpener opener;
  final CrashClipboardWriter _copy;
  final DateTime Function() _now;

  @override
  Future<CrashSubmissionResult> submit(CrashReport report) async {
    final safe = report.sanitized();
    final now = _now();
    final title = buildCrashIssueTitle(safe);
    final body = buildCrashIssueBody(safe, reportedAt: now);
    final config = await loadConfig();

    if (config.hasGithubToken) {
      try {
        final issueUrl = await client.createIssue(
          token: config.githubToken,
          title: title,
          body: body,
        );
        echoLog('启动', '崩溃报告已提交 GitHub：${issueUrl.host}');
        return CrashSubmissionResult.issueCreated(issueUrl);
      } catch (error, stackTrace) {
        // 有 token 但网络/权限失败：不重复弹崩溃框，降级到手动提交。
        echoLogError('后台错误', '崩溃报告自动上报失败，降级手动提交', error, stackTrace);
      }
    }

    var copied = false;
    try {
      await _copy(body);
      copied = true;
    } catch (error, stackTrace) {
      echoLogError('后台错误', '崩溃报告正文复制到剪贴板失败', error, stackTrace);
    }

    var opened = false;
    final url = buildCrashIssueUrl(safe, reportedAt: now);
    try {
      await opener.open(url.toString());
      opened = true;
    } catch (error, stackTrace) {
      echoLogError('后台错误', '打开 GitHub 新建 issue 页面失败', error, stackTrace);
    }

    echoLog('启动', '崩溃报告走手动提交（复制=${copied ? '成功' : '失败'}，打开页面=${opened ? '成功' : '失败'}）');
    return CrashSubmissionResult.manual(manualUrl: url, copied: copied, opened: opened);
  }

  static Future<void> _clipboardCopy(String text) => Clipboard.setData(ClipboardData(text: text));
}
