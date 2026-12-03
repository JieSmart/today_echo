/// 崩溃上报动作：先把报告/日志/配置打包成 zip；有 token 时上传到 GitHub
/// release 附件并创建 issue，没有 token 或上传失败时降级为「复制 zip 路径 +
/// 打开所在位置」。
library;

import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart' show CrashReportConfig;
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

import 'crash_archive.dart';
import 'external_url_opener.dart';
import 'github_crash_issue_client.dart';

enum CrashSubmissionKind { issueCreated, manualFallback }

final class CrashSubmissionResult {
  const CrashSubmissionResult.issueCreated(this.issueUrl, {this.assetUrl, this.zipPath})
    : kind = CrashSubmissionKind.issueCreated,
      manualUrl = null,
      copied = false,
      opened = false;

  const CrashSubmissionResult.manual({
    this.zipPath,
    required this.copied,
    required this.opened,
    this.manualUrl,
  }) : kind = CrashSubmissionKind.manualFallback,
       issueUrl = null,
       assetUrl = null;

  final CrashSubmissionKind kind;
  final Uri? issueUrl;
  final Uri? assetUrl;
  final Uri? manualUrl;
  final String? zipPath;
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
    required this.archiveBuilder,
    CrashArchiveOpener? openArchive,
    CrashClipboardWriter? copy,
    DateTime Function()? now,
  }) : _openArchive = openArchive ?? revealArchive,
       _copy = copy ?? _clipboardCopy,
       _now = now ?? DateTime.now;

  final CrashReportConfigLoader loadConfig;
  final CrashIssueClient client;
  final ExternalUrlOpener opener;
  final CrashArchiveBuilder archiveBuilder;
  final CrashArchiveOpener _openArchive;
  final CrashClipboardWriter _copy;
  final DateTime Function() _now;

  @override
  Future<CrashSubmissionResult> submit(CrashReport report) async {
    final watch = Stopwatch()..start();
    final safe = report.sanitized();
    EchoLog.verbose(EchoTag.diagnostics, '准备上报崩溃报告 ${safe.id}（${safe.errorType}）');
    final now = _now();
    final title = buildCrashIssueTitle(safe);
    final baseBody = buildCrashIssueBody(safe, reportedAt: now);
    final config = await loadConfig();
    EchoLog.debug(EchoTag.diagnostics, '崩溃上报配置：GitHub token=${config.hasGithubToken ? '有' : '无'}');

    File? zip;
    try {
      final built = await archiveBuilder.build(safe);
      zip = built;
      EchoLog.debug(EchoTag.diagnostics, '崩溃诊断包生成完成（${await built.length()} 字节）');
    } catch (error, stackTrace) {
      EchoLog.error(EchoTag.diagnostics, '崩溃诊断包生成失败', error, stackTrace);
    }

    if (config.hasGithubToken && zip != null) {
      try {
        final bytes = await zip.length();
        EchoLog.info(EchoTag.diagnostics, '上传崩溃诊断包到 GitHub（$bytes 字节）');
        final asset = await client.uploadArchive(
          token: config.githubToken,
          archive: zip,
          name: zip.uri.pathSegments.last,
        );
        EchoLog.debug(EchoTag.diagnostics, '诊断包上传完成，创建工单');
        final issueUrl = await client.createIssue(
          token: config.githubToken,
          title: title,
          body: '$baseBody\n\n### 附件\n[崩溃诊断压缩包]($asset)',
        );
        EchoLog.info(EchoTag.diagnostics, '崩溃报告已上传并创建工单：${issueUrl.host}');
        return CrashSubmissionResult.issueCreated(issueUrl, assetUrl: asset, zipPath: zip.path);
      } catch (error, stackTrace) {
        // 有 token 但上传/建单失败：不重复弹崩溃框，降级到本机 zip。
        EchoLog.error(EchoTag.diagnostics, '崩溃报告上传失败，降级为本地压缩包', error, stackTrace);
      }
    }

    if (zip != null) {
      var copied = false;
      try {
        await _copy(zip.path);
        copied = true;
      } catch (error, stackTrace) {
        EchoLog.error(EchoTag.diagnostics, '崩溃压缩包路径复制失败', error, stackTrace);
      }
      var opened = false;
      try {
        opened = await _openArchive(zip.path);
        EchoLog.debug(EchoTag.diagnostics, '打开崩溃压缩包所在位置：${opened ? '成功' : '不支持或失败'}');
      } catch (error, stackTrace) {
        EchoLog.error(EchoTag.diagnostics, '打开崩溃压缩包位置失败', error, stackTrace);
      }
      EchoLog.info(
        EchoTag.diagnostics,
        '崩溃报告走本地压缩包（复制=${copied ? '成功' : '失败'}，打开=${opened ? '成功' : '失败'}，'
        '${watch.elapsedMilliseconds}ms）',
      );
      return CrashSubmissionResult.manual(zipPath: zip.path, copied: copied, opened: opened);
    }

    // 连压缩包都生成失败：退回旧的「复制正文 + 打开新建工单页」。
    EchoLog.warning(EchoTag.diagnostics, '崩溃诊断包不可用，退回复制正文并打开工单页');
    var copied = false;
    try {
      await _copy(baseBody);
      copied = true;
    } catch (error, stackTrace) {
      EchoLog.error(EchoTag.diagnostics, '崩溃报告正文复制失败', error, stackTrace);
    }
    var opened = false;
    final url = buildCrashIssueUrl(safe, reportedAt: now);
    try {
      await opener.open(url.toString());
      opened = true;
    } catch (error, stackTrace) {
      EchoLog.error(EchoTag.diagnostics, '打开 GitHub 新建 issue 页面失败', error, stackTrace);
    }
    EchoLog.info(
      EchoTag.diagnostics,
      '崩溃报告手动提交兜底（复制=${copied ? '成功' : '失败'}，打开=${opened ? '成功' : '失败'}，'
      '${watch.elapsedMilliseconds}ms）',
    );
    return CrashSubmissionResult.manual(manualUrl: url, copied: copied, opened: opened);
  }

  static Future<void> _clipboardCopy(String text) => Clipboard.setData(ClipboardData(text: text));
}
