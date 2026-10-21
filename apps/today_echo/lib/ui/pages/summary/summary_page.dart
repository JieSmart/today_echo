/// 总结页：三态对齐原型 screens-summary.jsx——
/// 空态（无 confirmed 片段且无总结）/ 待生成（左片段清单 + 右隐私面板）/
/// 生成中（三步定时动画）/ 完成（衬线 Markdown + 操作行 + 隐私面板）。
/// 宽屏 sum-grid 两栏（右栏 292 固定宽），窄屏上下。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gpt_markdown/gpt_markdown.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers/providers.dart';
import '../../theme/theme.dart';
import '../../widgets/format.dart';
import '../../widgets/page_layout.dart';
import '../today/date_switcher.dart';

/// 是否「今天」（本地时区自然日）。
bool _isToday(DateTime day) {
  final now = DateTime.now();
  return day.year == now.year && day.month == now.month && day.day == now.day;
}

/// 页内便捷取 l10n。
extension on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this)!;
}

/// 生成中三步动画的步进时刻（原型 setTimeout 1.5s / 3.3s）。
const _step1Delay = Duration(milliseconds: 1500);
const _step2Delay = Duration(milliseconds: 3300);

/// 总结页。
final class SummaryPage extends ConsumerStatefulWidget {
  const SummaryPage({super.key});

  @override
  ConsumerState<SummaryPage> createState() => _SummaryPageState();
}

final class _SummaryPageState extends ConsumerState<SummaryPage> {
  /// 正在生成的日期；生成态按日期隔离——A 日生成中切到 B 日不能把
  /// 「正在生成」错挂到 B 日头上（2026-10-21 走查实录：10-20 补生成
  /// 期间切回 10-21，页面误显「正在生成今日总结（3 段）」）。
  DateTime? _generatingDay;

  /// 生成失败的日期与错误；同样只挂在出错的那天。
  DateTime? _generateErrorDay;
  String? _generateError;
  int _step = 0;
  Timer? _step1Timer;
  Timer? _step2Timer;

  /// [day] 与正在生成/出错的是否同一天。
  bool _isScopedTo(DateTime day, DateTime? scoped) =>
      scoped != null &&
      scoped.year == day.year &&
      scoped.month == day.month &&
      scoped.day == day.day;

  @override
  void dispose() {
    _cancelStepTimers();
    super.dispose();
  }

  void _cancelStepTimers() {
    _step1Timer?.cancel();
    _step2Timer?.cancel();
    _step1Timer = null;
    _step2Timer = null;
  }

  Future<void> _generate(DateTime day) async {
    echoLog('总结', '用户点击「立即生成」（${formatDayLabel(day)}）');
    setState(() {
      _generatingDay = day;
      _generateError = null;
      _generateErrorDay = null;
      _step = 0;
    });
    _step1Timer = Timer(_step1Delay, () {
      if (mounted) {
        setState(() => _step = 1);
      }
    });
    _step2Timer = Timer(_step2Delay, () {
      if (mounted) {
        setState(() => _step = 2);
      }
    });
    try {
      await ref.read(summaryControllerProvider).generateNow(day);
    } catch (error) {
      if (mounted) {
        setState(() {
          _generateError = error.toString();
          _generateErrorDay = day;
        });
      }
    } finally {
      _cancelStepTimers();
      if (mounted) {
        setState(() {
          _generatingDay = null;
          _step = 0;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final day = ref.watch(selectedDayProvider);
    final summaryAsync = ref.watch(summaryOfDayProvider(day));
    final clipsAsync = ref.watch(recordingsOfDayProvider(day));
    final l10n = AppLocalizations.of(context)!;
    // 历史日期也允许补生成：当天忘了点，第二天就永远没有总结是产品缺陷。
    final isToday = _isToday(day);

    // 参与清单：当天的 confirmed 片段（其余状态不参与总结）。
    final confirmedClips = clipsAsync.maybeWhen(
      data: (list) => list.where((r) => r.triage == TriageStatus.confirmed).toList(),
      orElse: () => const <Recording>[],
    );
    final clipCount = clipsAsync.maybeWhen(data: (list) => list.length, orElse: () => 0);
    final pendingCount = clipsAsync.maybeWhen(
      data: (list) => list.where((r) => r.triage == TriageStatus.pending).length,
      orElse: () => 0,
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tabSummary)),
      body: SafeArea(
        child: PageFrame(
          child: PagePadding(
            child: ListView(
              children: [
                // 日期只保留 DateSwitcher 一处（原 SummaryDayHeader 与其重复）。
                DateSwitcher(day: day),
                const SizedBox(height: 12),
                if (_isScopedTo(day, _generatingDay))
                  _GeneratingSteps(step: _step, clipCount: confirmedClips.length)
                else ...[
                  const _LlmKeyHint(),
                  summaryAsync.when(
                    loading: () => const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(),
                      ),
                    ),
                    error: (error, _) => Center(child: Text('${l10n.loadFailed}: $error')),
                    data: (summary) => _SummaryBody(
                      summary: summary,
                      clips: confirmedClips,
                      clipCount: clipCount,
                      pendingCount: pendingCount,
                      isToday: isToday,
                      generateError: _isScopedTo(day, _generateErrorDay) ? _generateError : null,
                      onGenerate: () => _generate(day),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 没配大模型时的引导卡：点「去配置」直达设置的大模型分组。
///
/// 零配置兜底：首次使用不强制配置，但用到时必须告诉用户「缺什么、去哪填」，
/// 而不是在点总结时抛一句技术错误。
final class _LlmKeyHint extends ConsumerWidget {
  const _LlmKeyHint();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final configured = ref.watch(llmKeyConfiguredProvider).value ?? true;
    if (configured) {
      return const SizedBox.shrink();
    }
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final palette = context.echo;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        key: const Key('llm-key-hint'),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: palette.accent.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: palette.accent.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.llmKeyMissingTitle,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 2),
            Text(
              l10n.llmKeyMissingBody,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('go-llm-settings'),
              onPressed: () => GoRouter.maybeOf(context)?.go('/settings'),
              child: Text(l10n.llmGoConfigure),
            ),
          ],
        ),
      ),
    );
  }
}

final class _SummaryBody extends ConsumerWidget {
  const _SummaryBody({
    required this.summary,
    required this.clips,
    required this.clipCount,
    required this.pendingCount,
    required this.isToday,
    required this.generateError,
    required this.onGenerate,
  });

  final DailySummary? summary;
  final List<Recording> clips;

  /// 当天片段总数与待确认数（区分「没录到」与「还没确认」）。
  final int clipCount;
  final int pendingCount;
  final bool isToday;
  final String? generateError;
  final VoidCallback onGenerate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasSummary = summary != null && summary!.markdown.isNotEmpty;
    final Widget body;
    if (hasSummary) {
      body = _DoneBody(summary: summary!, clips: clips, onGenerate: onGenerate);
    } else if (clips.isEmpty) {
      if (clipCount == 0) {
        body = const _EmptyBody();
      } else if (pendingCount > 0) {
        body = _PendingNeedsDecision(count: pendingCount);
      } else {
        // 有片段但都进了最近删除。
        body = const _EmptyBody(onlyTrashed: true);
      }
    } else {
      body = _PendingBody(clips: clips, onGenerate: onGenerate, isToday: isToday);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (generateError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              userFacingError(generateError!),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        body,
      ],
    );
  }
}

/// 把异常文本变成用户语言：去掉 `SummaryException:` 这类技术前缀。
String userFacingError(String raw) {
  final text = raw.trim();
  const prefix = 'SummaryException:';
  if (text.startsWith(prefix)) {
    final rest = text.substring(prefix.length).trim();
    // 去掉「（原因：…）」的技术尾巴。
    final paren = rest.indexOf('（原因：');
    return paren > 0 ? rest.substring(0, paren) : rest;
  }
  return '生成失败，请稍后重试（$text）';
}

/// 有片段、但一段都没确认：引导去归置，而不是说「没录到对话」。
final class _PendingNeedsDecision extends StatelessWidget {
  const _PendingNeedsDecision({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Center(
        child: Column(
          children: [
            Icon(LucideIcons.layers, size: 26, color: scheme.outline),
            const SizedBox(height: 12),
            Text(l10n.sumPendingClipsTitle(count), style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              l10n.sumPendingClipsBody,
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              key: const Key('go-sort-from-summary'),
              onPressed: () => GoRouter.maybeOf(context)?.go('/sort'),
              child: Text(l10n.tabSort),
            ),
          ],
        ),
      ),
    );
  }
}

/// 空态：没有可总结的内容，不调用模型（原型 .empty + 「回今天看看」）。
final class _EmptyBody extends StatelessWidget {
  const _EmptyBody({this.onlyTrashed = false});

  /// 有片段、但都进了最近删除（不是「没录到」）。
  final bool onlyTrashed;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Center(
        child: Column(
          children: [
            Icon(LucideIcons.feather, size: 26, color: scheme.outline),
            const SizedBox(height: 12),
            Text(
              onlyTrashed ? l10n.sumOnlyTrashedTitle : l10n.sumEmptyTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              onlyTrashed ? l10n.sumOnlyTrashedBody : l10n.sumEmptyBody,
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              key: const Key('back-to-today'),
              onPressed: () => GoRouter.maybeOf(context)?.go('/'),
              child: Text(l10n.sumBackToToday),
            ),
          ],
        ),
      ),
    );
  }
}

/// 待生成：左列参与片段清单 + 琥珀主按钮；右列隐私面板。
final class _PendingBody extends ConsumerWidget {
  const _PendingBody({required this.clips, required this.onGenerate, this.isToday = true});

  final List<Recording> clips;
  final VoidCallback onGenerate;

  /// 历史日期补生成时按钮文案不同（「补生成这天的总结」）。
  final bool isToday;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final settings = ref.watch(settingsProvider).value ?? const AppSettings();
    final host = Uri.tryParse(settings.llmBaseUrl)?.host ?? '';

    final left = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text.rich(
            TextSpan(
              text: l10n.sumWillSend(clips.length),
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
              children: [
                TextSpan(
                  text: l10n.sumYourLlmSuffix,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
        // 参与片段清单（原型 .part-list/.part-item）。
        Column(
          key: const Key('part-list'),
          children: [
            for (final clip in clips)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _PartItem(recording: clip, key: Key('part-item-${clip.id}')),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 6,
          children: [
            FilledButton.icon(
              key: const Key('generate-now'),
              onPressed: onGenerate,
              style: FilledButton.styleFrom(
                backgroundColor: context.echo.accent,
                foregroundColor: context.echo.onAccent,
              ),
              icon: const Icon(LucideIcons.feather, size: 14),
              label: Text(isToday ? l10n.sumGenerate : l10n.sumGenerateForDay),
            ),
            Text(
              l10n.sumGlossaryNote,
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ],
    );

    final right = _PrivacyPanel(
      clips: clips,
      footer: Text(
        l10n.sumTargetLlm(settings.llmModel, host.isEmpty ? '-' : host),
        style: _panelFooterStyle(context),
      ),
    );

    return _SumGrid(left: left, right: right);
  }
}

/// 生成中：三步 sum-steps（完成=青瓷✓圈、当前=琥珀圈、未到=灰圈）。
final class _GeneratingSteps extends StatelessWidget {
  const _GeneratingSteps({required this.step, required this.clipCount});

  final int step;
  final int clipCount;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final palette = context.echo;
    final jade = palette.isDark ? EchoColors.jade : EchoColors.jadeDeep;

    Widget stepRow({required int index}) {
      final done = step > index;
      final running = step == index;
      final color = done
          ? scheme.onSurfaceVariant
          : running
          ? scheme.onSurface
          : scheme.onSurfaceVariant.withValues(alpha: 0.55);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: done ? jade : (running ? palette.accentOnSurface : scheme.outlineVariant),
                  width: 1.5,
                ),
              ),
              alignment: Alignment.center,
              child: done
                  ? Text('✓', style: text.labelSmall?.copyWith(color: jade, height: 1))
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Text(
                  index == 0
                      ? l10n.sumStepAssemble(clipCount)
                      : (index == 1 ? l10n.sumStepSend : l10n.sumStepSave),
                  style: text.bodyMedium?.copyWith(color: color),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 32),
          child: Column(
            key: const Key('sum-steps'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    l10n.sumGenerating,
                    style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              stepRow(index: 0),
              stepRow(index: 1),
              stepRow(index: 2),
            ],
          ),
        ),
      ),
    );
  }
}

/// 完成态：衬线 Markdown 正文 + 操作行（重新生成 / 飞书）+ 已存本机小字；右列隐私面板。
final class _DoneBody extends ConsumerWidget {
  const _DoneBody({required this.summary, required this.clips, required this.onGenerate});

  final DailySummary summary;
  final List<Recording> clips;

  /// 「重新生成」（会覆盖当前总结，生成前确认）。
  final VoidCallback onGenerate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    // 本地文件写失败时不能假装「已存至本机」。
    final savedPath = summary.localPath;

    final left = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 阅读行宽：Markdown 正文限制在舒适区间，宽屏不全宽拉满。
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: SizedBox(
              width: double.infinity,
              // gpt_markdown：LLM 输出容错 + 任务清单/引用块内置支持。
              child: GptMarkdown(
                key: const Key('summary-markdown'),
                summary.markdown,
                style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                  // 总结正文用衬线（原型 .md：font-family: var(--serif)）。
                  fontFamily: EchoFonts.serif,
                  fontFamilyFallback: EchoFonts.serifFallback,
                  height: 1.8,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton.icon(
              key: const Key('regenerate'),
              onPressed: () => _confirmRegenerate(context),
              icon: const Icon(LucideIcons.refreshCw, size: 18),
              label: Text(l10n.sumRegenerate),
            ),
            if (summary.feishuUrl != null)
              OutlinedButton.icon(
                key: const Key('feishu-link'),
                onPressed: () => _showFeishuLink(context, summary.feishuUrl!),
                icon: const Icon(LucideIcons.link, size: 18),
                label: Text(l10n.openFeishu),
              ),
            Text(
              savedPath == null ? l10n.sumSavedDbOnly : l10n.sumSavedAt(savedPath),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: savedPath == null
                    ? Theme.of(context).colorScheme.error
                    : Theme.of(context).colorScheme.onSurfaceVariant,
                fontFamily: EchoFonts.mono,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ],
    );

    final right = _PrivacyPanel(
      clips: clips,
      footer: Text(l10n.sumPrivacyOnce, style: _panelFooterStyle(context)),
    );

    return _SumGrid(left: left, right: right);
  }

  /// 重新生成会覆盖当前总结：先确认，避免手滑丢上一版。
  Future<void> _confirmRegenerate(BuildContext context) async {
    final l10n = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.sumRegenerateConfirmTitle),
        content: Text(l10n.sumRegenerateConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            key: const Key('confirm-regenerate'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.sumRegenerate),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      onGenerate();
    }
  }

  void _showFeishuLink(BuildContext context, String url) {
    final l10n = context.l10n;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.summaryLinkTitle),
        content: SelectableText(url),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: url));
              if (dialogContext.mounted) {
                ScaffoldMessenger.of(dialogContext)
                    .showSnackBar(SnackBar(content: Text(l10n.copied)));
              }
            },
            child: Text(l10n.copyLink),
          ),
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: Text(l10n.close)),
        ],
      ),
    );
  }
}

/// sum-grid：宽屏两栏（右栏 292 固定宽），窄屏上下。
final class _SumGrid extends StatelessWidget {
  const _SumGrid({required this.left, required this.right});

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    if (!isWideContent(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [left, const SizedBox(height: 18), right],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: left),
        const SizedBox(width: 18),
        SizedBox(width: 292, child: right),
      ],
    );
  }
}

/// 参与片段清单的一行（原型 .part-item）：等宽时间区间 + 标题 + N 人·时长。
final class _PartItem extends ConsumerWidget {
  const _PartItem({super.key, required this.recording});

  final Recording recording;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final transcriptAsync = ref.watch(transcriptProvider(recording.id));
    final transcript = transcriptAsync.value;
    final speakers = transcript?.utterances
        .map((Utterance u) => u.speaker)
        .whereType<int>()
        .toSet()
        .length;
    final title = recording.title ?? transcript?.utterances.firstOrNull?.text ?? '';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        children: [
          Text(
            '${formatClock(recording.startedAt)} – ${formatClock(recording.endedAt)}',
            style: text.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontFamily: EchoFonts.mono,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            speakers == null
                ? formatDuration(recording.duration)
                : '${context.l10n.speakerCount(speakers)} · ${formatDuration(recording.duration)}',
            style: text.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// 隐私面板（原型 .priv-panel）：青瓷描边淡底 + ✓/✕ 四项清单。
final class _PrivacyPanel extends ConsumerWidget {
  const _PrivacyPanel({required this.clips, required this.footer});

  final List<Recording> clips;
  final Widget footer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final settings = ref.watch(settingsProvider).value ?? const AppSettings();
    final jade = context.echo.isDark ? EchoColors.jade : EchoColors.jadeDeep;

    // 字数统计：逐段取文字稿，累计 utterance 文本长度。
    var words = 0;
    for (final clip in clips) {
      final transcript = ref.watch(transcriptProvider(clip.id)).value;
      if (transcript != null) {
        words += transcript.utterances.fold<int>(0, (sum, Utterance u) => sum + u.text.length);
      }
    }

    Widget line({required bool yes, required String label}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            yes ? '✓' : '✕',
            style: text.labelMedium?.copyWith(color: yes ? jade : EchoColors.danger),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              label,
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant, height: 1.5),
            ),
          ),
        ],
      ),
    );

    return Container(
      key: const Key('priv-panel'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: EchoColors.jade.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: EchoColors.jade.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.shield, size: 14, color: jade),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  l10n.sumPrivacyTitle,
                  style: text.labelLarge?.copyWith(color: jade, fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          line(yes: true, label: l10n.sumPrivacyYesText(clips.length, words)),
          line(yes: true, label: l10n.sumPrivacyYesGlossary(settings.glossary.length)),
          line(yes: false, label: l10n.sumPrivacyNoAudio),
          line(yes: false, label: l10n.sumPrivacyNoPath),
          const SizedBox(height: 10),
          DefaultTextStyle.merge(style: _panelFooterStyle(context), child: footer),
        ],
      ),
    );
  }
}

TextStyle _panelFooterStyle(BuildContext context) =>
    Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.7) ??
    const TextStyle();
