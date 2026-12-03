/// 崩溃工单正文与 GitHub 新建 issue 链接（纯 Dart，可单测）。
///
/// 正文分两段：先给开发者/用户都能看懂的大白话，再附技术附录（堆栈与
/// 最近日志）。全部内容先经 [CrashReport.sanitized] 脱敏；正文过长时按
/// URL 长度上限截断，并保留「已复制」提示。
library;

import '../config/app_identity.dart';
import 'crash_report.dart';

/// GitHub 新建 issue 的默认 URL 长度上限（留足编码与代理余量）。
const int crashIssueMaxUrlLength = 7000;

/// 标题格式：`[崩溃] v<版本> <平台> <错误摘要>`。
String buildCrashIssueTitle(CrashReport report) {
  final safe = report.sanitized();
  return '[崩溃] v${safe.appVersion} ${safe.platform} ${_shortSummary(safe.summary, 60)}';
}

/// 工单正文：大白话 + 技术附录。
String buildCrashIssueBody(CrashReport report, {required DateTime reportedAt}) {
  final safe = report.sanitized();
  final buffer = StringBuffer()
    ..writeln('## 发生了什么')
    ..writeln()
    ..writeln('应用上次使用中发生了错误。下面是自动收集的信息，已做脱敏处理。')
    ..writeln()
    ..writeln('- 发生时间：${_formatDateTime(safe.occurredAt)}')
    ..writeln('- 上报时间：${_formatDateTime(reportedAt)}')
    ..writeln('- 应用版本：v${safe.displayVersion}')
    ..writeln('- 运行平台：${safe.platform}')
    ..writeln('- 系统版本：${safe.osVersion}')
    ..writeln('- 错误摘要：${safe.summary}')
    ..writeln();

  if (safe.aiExplanation.isNotEmpty) {
    buffer
      ..writeln('## AI 推测的原因（仅供参考）')
      ..writeln()
      ..writeln(safe.aiExplanation)
      ..writeln();
  }

  buffer
    ..writeln('## 技术附录')
    ..writeln()
    ..writeln('### 错误类型')
    ..writeln()
    ..writeln('```text')
    ..writeln(safe.errorType)
    ..writeln('```')
    ..writeln()
    ..writeln('### 错误详情')
    ..writeln()
    ..writeln('```text')
    ..writeln(safe.message)
    ..writeln('```')
    ..writeln()
    ..writeln('### 堆栈')
    ..writeln()
    ..writeln('```text')
    ..writeln(safe.stack.isEmpty ? '（无堆栈）' : safe.stack)
    ..writeln('```')
    ..writeln();

  if (safe.lastAction.isNotEmpty || safe.recentPage.isNotEmpty) {
    buffer
      ..writeln('### 最近线索')
      ..writeln();
    if (safe.recentPage.isNotEmpty) buffer.writeln('- 页面：${safe.recentPage}');
    if (safe.lastAction.isNotEmpty) buffer.writeln('- 操作：${safe.lastAction}');
    buffer.writeln();
  }

  buffer
    ..writeln('### 最近日志（最后 ${safe.recentLogs.length} 行）')
    ..writeln()
    ..writeln('```text')
    ..writeln(safe.recentLogs.isEmpty ? '（无日志）' : safe.recentLogs.join('\n'))
    ..writeln('```')
    ..writeln()
    ..writeln('> 说明：报告不包含录音、转写或总结正文；日志只保留链路元信息。');
  return buffer.toString();
}

/// 生成 GitHub「新建 issue」链接；正文超过 [maxUrlLength] 时从尾部截断并
/// 追加截断说明（完整正文仍由调用方复制到剪贴板）。
Uri buildCrashIssueUrl(
  CrashReport report, {
  required DateTime reportedAt,
  int maxUrlLength = crashIssueMaxUrlLength,
}) {
  final title = buildCrashIssueTitle(report);
  final body = buildCrashIssueBody(report, reportedAt: reportedAt);
  final direct = _issueUri(title, body);
  if (direct.toString().length <= maxUrlLength) return direct;

  const marker = '\n\n---\n（正文过长已截断；完整报告已复制到剪贴板。）';
  var best = _issueUri(title, marker.trim());
  var low = 0;
  var high = body.length;
  while (low <= high) {
    final mid = (low + high) ~/ 2;
    final candidate = _issueUri(title, '${body.substring(0, mid)}$marker');
    if (candidate.toString().length <= maxUrlLength) {
      best = candidate;
      low = mid + 1;
    } else {
      high = mid - 1;
    }
  }
  return best;
}

Uri _issueUri(String title, String body) => Uri.https(
  'github.com',
  '/${AppIdentity.githubRepository}/issues/new',
  {'title': title, 'body': body},
);

String _shortSummary(String summary, int max) =>
    summary.length <= max ? summary : '${summary.substring(0, max)}…';

String _formatDateTime(DateTime at) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${at.year.toString().padLeft(4, '0')}-${two(at.month)}-${two(at.day)} '
      '${two(at.hour)}:${two(at.minute)}:${two(at.second)}';
}
