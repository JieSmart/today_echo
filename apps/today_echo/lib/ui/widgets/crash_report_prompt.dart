/// 启动后的崩溃提示：首帧后检查最早一条未展示报告，弹一次即标记已展示。
///
/// 只展示一条；按钮无论选「上报」还是「不用了」都会标记，之后不再弹同一
/// 条。上报结果用独立提示框，绝不重复弹崩溃框。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../l10n/app_localizations.dart';
import '../../services/crash_report/crash_report_service.dart';
import '../providers/crash_explanation_provider.dart';
import '../providers/providers.dart';

enum CrashPromptChoice { report, dismiss }

/// 崩溃提示两个动作按钮的统一尺寸口径。
///
/// Prism 的 `AlertDialog` 只给 text 槽注入 48 高/贴边 padding，filled 槽没有，
/// 两个按钮并排会一高一矮；这里对两者显式给同一份尺寸，不改库。
final prism.ButtonStyle _actionStyle = prism.ButtonStyle.from(
  minimumSize: const Size(0, 48),
  padding: const EdgeInsets.symmetric(horizontal: 16),
  tapTargetSize: prism.TapTargetSize.shrinkWrap,
);

/// 包住 App home 的启动检查器（`TodayEchoApp` 在根上挂一层）。
final class CrashReportPromptHost extends ConsumerStatefulWidget {
  const CrashReportPromptHost({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<CrashReportPromptHost> createState() => _CrashReportPromptHostState();
}

final class _CrashReportPromptHostState extends ConsumerState<CrashReportPromptHost> {
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkPending());
  }

  Future<void> _checkPending() async {
    if (_checking) return;
    _checking = true;
    // 崩溃提示优先：检查/弹窗期间置忙，更新说明等它结束后再检查，避免
    // 两个启动弹窗叠在一起。
    ref.read(crashPromptActiveProvider.notifier).set(true);
    try {
      final store = ref.read(crashReportStoreProvider);
      CrashReport? report;
      try {
        report = await store.oldestPending();
      } catch (error, stackTrace) {
        EchoLog.error('后台错误', '读取待展示崩溃报告失败', error, stackTrace);
        return;
      }
      if (!mounted || report == null) return;

      EchoLog.info('诊断', '展示崩溃提示（${report.id}，版本=${report.displayVersion}）');
      final reportId = report.id;
      Future<String?> explanation;
      if (report.aiExplanation.isNotEmpty) {
        explanation = Future<String?>.value(report.aiExplanation);
      } else {
        try {
          explanation = ref.read(crashExplanationServiceProvider).explain(report);
        } catch (_) {
          // 测试/异常装配下没有 LLM 配置：不展示 AI 区，不影响崩溃提示。
          explanation = Future<String?>.value();
        }
      }

      final choice = await prism.showFloatingDialog<CrashPromptChoice>(
        context: context,
        dismissible: false,
        child: CrashReportDialog(report: report, explanation: explanation),
      );
      EchoLog.info('诊断', '崩溃提示用户选择：${choice?.name ?? '关闭'}（$reportId）');

      // 无论用户点哪个按钮（甚至弹窗被系统关掉），弹过就不再弹。
      try {
        await store.markDisplayed(report.id);
      } catch (error, stackTrace) {
        EchoLog.error('后台错误', '标记崩溃报告已展示失败', error, stackTrace);
      }

      // AI 解释可能晚于弹窗返回：先 markDisplayed，再把解释读改写落盘
      //（保留 displayed，避免覆盖成未展示）。
      unawaited(
        explanation
            .then((text) async {
              if (text == null || text.isEmpty) return;
              await _saveExplanation(store, reportId, text);
            })
            .catchError((Object _) {}),
      );

      if (!mounted || choice != CrashPromptChoice.report) return;
      CrashSubmissionResult result;
      try {
        result = await ref.read(crashReportSubmitterProvider).submit(report);
      } catch (error, stackTrace) {
        // 上报链路自己已做网络降级；这里再兜住意外异常（归档/读取配置抛错），
        // 不能让用户点完「上报」后什么反馈都没有。
        echoLogError('后台错误', '崩溃上报失败，降级为手动提示', error, stackTrace);
        result = const CrashSubmissionResult.manual(copied: false, opened: false);
      }
      if (!mounted) return;
      EchoLog.info('诊断', '崩溃上报结果：${result.kind.name}');
      await _showResult(result);
    } finally {
      _checking = false;
      ref.read(crashPromptActiveProvider.notifier).set(false);
    }
  }

  Future<void> _saveExplanation(CrashReportStore store, String id, String text) async {
    try {
      final all = await store.loadAll();
      for (final report in all) {
        if (report.id != id) continue;
        if (report.aiExplanation.isEmpty) {
          await store.save(report.copyWith(aiExplanation: text));
        }
        return;
      }
    } catch (error, stackTrace) {
      EchoLog.error('后台错误', '保存崩溃 AI 解释失败', error, stackTrace);
    }
  }

  Future<void> _showResult(CrashSubmissionResult result) async {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    if (result.kind == CrashSubmissionKind.issueCreated) {
      final url = result.issueUrl?.toString() ?? '';
      await prism.showFloatingDialog<void>(
        context: context,
        child: prism.AlertDialog(
          title: l10n.crashSubmittedTitle,
          actions: [
            prism.TextButton(
              key: const Key('crash-copy-link'),
              onPressed: () => Clipboard.setData(ClipboardData(text: url)),
              child: Text(l10n.crashCopyLink),
            ),
            prism.FilledButton(
              key: const Key('crash-result-ok'),
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.crashResultOk),
            ),
          ],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.crashSubmittedBody),
              const SizedBox(height: 10),
              Text(
                url,
                style: prism.AppTextStyle.caption1
                    .of(context)
                    .copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      );
      return;
    }

    final detail = result.zipPath ?? result.manualUrl?.toString() ?? '';
    final body = switch ((result.copied, result.opened)) {
      (true, true) => l10n.crashManualBody(detail),
      (true, false) => l10n.crashManualCopyOnly(detail),
      _ => l10n.crashManualFailed(detail),
    };
    await prism.showFloatingDialog<void>(
      context: context,
      child: prism.AlertDialog(
        title: result.copied ? l10n.crashCopiedTitle : l10n.crashManualFailedTitle,
        actions: [
          prism.FilledButton(
            key: const Key('crash-result-ok'),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.crashResultOk),
          ),
        ],
        child: Text(body),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// 崩溃提示本体：时间、版本、错误摘要，详情可展开。
final class CrashReportDialog extends StatefulWidget {
  const CrashReportDialog({super.key, required this.report, this.explanation});

  final CrashReport report;

  /// AI 大白话原因（null = 不展示 AI 区）；加载中显示 loading。
  final Future<String?>? explanation;

  @override
  State<CrashReportDialog> createState() => _CrashReportDialogState();
}

final class _CrashReportDialogState extends State<CrashReportDialog> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    final caption = prism.AppTextStyle.caption1
        .of(context)
        .copyWith(color: scheme.onSurfaceVariant);
    final report = widget.report;

    Widget row(String label, String value) => Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 66, child: Text(label, style: caption)),
          Expanded(
            child: Text(value, style: caption.copyWith(color: scheme.onSurface)),
          ),
        ],
      ),
    );

    return prism.AlertDialog(
      title: l10n.crashDialogTitle,
      actions: [
        prism.TextButton(
          key: const Key('crash-dismiss'),
          onPressed: () => Navigator.of(context).pop(CrashPromptChoice.dismiss),
          style: _actionStyle,
          child: Text(l10n.crashDialogDismiss),
        ),
        prism.FilledButton(
          key: const Key('crash-report'),
          onPressed: () => Navigator.of(context).pop(CrashPromptChoice.report),
          style: _actionStyle,
          child: Text(l10n.crashDialogReport),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.crashDialogIntro),
          const SizedBox(height: 8),
          row(l10n.crashDialogTime, _formatDateTime(report.occurredAt)),
          row(l10n.crashDialogVersion, report.displayVersion),
          row(l10n.crashDialogError, report.summary),
          if (widget.explanation != null)
            _AiExplanation(explanation: widget.explanation!, captionStyle: caption),
          if (_expanded) ...[
            const SizedBox(height: 10),
            Text(
              l10n.crashDialogDetailsTitle,
              style: caption.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: SingleChildScrollView(
                child: Text(
                  '${report.message}\n\n${report.stack.isEmpty ? l10n.crashDialogNoStack : report.stack}',
                  style: prism.AppTextStyle.caption1.of(context),
                ),
              ),
            ),
          ],
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: prism.TextButton(
              key: const Key('crash-details-toggle'),
              onPressed: () => setState(() => _expanded = !_expanded),
              child: Text(_expanded ? l10n.crashDialogHideDetails : l10n.crashDialogShowDetails),
            ),
          ),
        ],
      ),
    );
  }
}

/// 崩溃弹窗里的 AI 原因区：加载态 → 四段文本 + 隐私说明；失败/空不占位。
final class _AiExplanation extends StatelessWidget {
  const _AiExplanation({required this.explanation, required this.captionStyle});

  final Future<String?> explanation;
  final TextStyle captionStyle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return FutureBuilder<String?>(
      future: explanation,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              children: [
                prism.ActivityIndicator(size: 14, semanticLabel: l10n.crashAiLoading),
                const SizedBox(width: 8),
                Expanded(child: Text(l10n.crashAiLoading, style: captionStyle)),
              ],
            ),
          );
        }
        final text = snapshot.data;
        if (text == null || text.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.crashAiTitle, style: captionStyle.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 200),
                child: SingleChildScrollView(child: Text(text, style: captionStyle)),
              ),
              const SizedBox(height: 4),
              Text(l10n.crashAiPrivacy, style: captionStyle),
            ],
          ),
        );
      },
    );
  }
}

String _formatDateTime(DateTime at) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${at.year.toString().padLeft(4, '0')}-${two(at.month)}-${two(at.day)} '
      '${two(at.hour)}:${two(at.minute)}';
}
