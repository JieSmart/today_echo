/// 总结页：三态对齐原型 screens-summary.jsx——
/// 空态（无 confirmed 片段且无总结）/ 待生成（左片段清单 + 右隐私面板）/
/// 生成中（三步定时动画）/ 完成（衬线 Markdown + 操作行 + 隐私面板）。
/// 宽屏 sum-grid 两栏（右栏 292 固定宽），窄屏上下。
///
/// 环 7 起全 Prism：日/周切换 = `SegmentedControl`（UI.md §4.4）；生成/操作
/// 按钮 = FilledButton / OutlinedButton；加载 = `ActivityIndicator`；
/// gpt_markdown 保留外库但**显式配色接线**（M5：Prism 树下无 Material
/// Theme 祖先，不接线会落 Material 回落主题紫色 M3，见 [_markdownHost]）。
/// 确认/链接弹窗（环 10 起）= `showFloatingDialog` + `AlertDialog`（链接用
/// Prism SelectableText），「已复制」轻提示走顶部 Banner（info 中性级）；
/// 生成/失败文案逻辑（sanitizeSummaryError）不动。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gpt_markdown/gpt_markdown.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../../l10n/app_localizations.dart';
import '../../../services/summary_error_sanitizer.dart';
import '../../providers/nav_providers.dart';
import '../../providers/providers.dart';
import '../../providers/ui_prefs_provider.dart';
import '../../theme/theme.dart';
import '../../widgets/format.dart';
import '../../widgets/page_layout.dart';
import '../settings/settings_sections.dart';
import '../today/date_switcher.dart';
import '../today/today_page.dart';

/// 是否「今天」（本地时区自然日）。
bool _isToday(DateTime day) {
  final now = DateTime.now();
  return day.year == now.year && day.month == now.month && day.day == now.day;
}

/// 周视图里某天的星期简称；中文「一二…日」，英文按 locale 取单字母。
String _weekdayLabel(BuildContext context, int weekday) {
  final zh = Localizations.localeOf(context).languageCode == 'zh';
  if (zh) {
    return const ['', '一', '二', '三', '四', '五', '六', '日'][weekday];
  }
  return const ['', 'M', 'T', 'W', 'T', 'F', 'S', 'S'][weekday];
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
  /// 是否切到「本周回响」周视图（日总结仍是默认视图）。
  bool _weekMode = false;

  /// 正在生成的周（周一）；周生成态与日生成态互不干扰。
  bool _generatingWeek = false;

  /// 周生成失败的文案（已净化）。
  String? _weekGenerateError;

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
  void initState() {
    super.initState();
    EchoLog.debug('页面', '进入「总结」页');
  }

  @override
  void dispose() {
    EchoLog.debug('页面', '离开「总结」页');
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
    EchoLog.info('总结', '用户点击「立即生成」（${formatDayLabel(day)}）');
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
      EchoLog.info('总结', '日总结生成结束（${formatDayLabel(day)}）');
    } catch (error, stackTrace) {
      EchoLog.error('总结', '日总结生成失败（${formatDayLabel(day)}）', error, stackTrace);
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

  /// 生成本周回响（同样只在用户点击时发生）。
  Future<void> _generateWeek(DateTime weekStart) async {
    EchoLog.info('总结', '用户点击生成本周回响（${formatDayLabel(weekStart)} 起）');
    setState(() {
      _generatingWeek = true;
      _weekGenerateError = null;
    });
    try {
      await ref.read(weeklySummaryGenerateProvider)(weekStart);
      EchoLog.info('总结', '本周回响生成结束（${formatDayLabel(weekStart)} 起）');
    } catch (error, stackTrace) {
      EchoLog.error('总结', '本周回响生成失败（${formatDayLabel(weekStart)} 起）', error, stackTrace);
      if (mounted) {
        setState(() => _weekGenerateError = error.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _generatingWeek = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final day = ref.watch(selectedDayProvider);
    final summaryAsync = ref.watch(summaryOfDayProvider(day));
    final clipsAsync = ref.watch(recordingsOfDayProvider(day));
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    // 历史日期也允许补生成：当天忘了点，第二天就永远没有总结是产品缺陷。
    final isToday = _isToday(day);

    // 总结 / 片段流的异步失败各记一条。
    ref.listen(summaryOfDayProvider(day), (_, next) {
      if (next.hasError) {
        EchoLog.error('页面', '总结页读取日总结失败（${formatDayLabel(day)}）', next.error, next.stackTrace);
      }
    });
    ref.listen(recordingsOfDayProvider(day), (_, next) {
      if (next.hasError) {
        EchoLog.error('页面', '总结页读取当天片段失败（${formatDayLabel(day)}）', next.error, next.stackTrace);
      }
    });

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

    return SafeArea(
      child: PageFrame(
        child: PagePadding(
          child: ListView(
            children: [
              // 页面标题（原型 .screen-head h2）：衬线页面级显式样式（UI.md
              // §2.3）。桌面（侧栏可见）不渲染——侧栏已标明当前页，标题只属
              // 窄屏（C6）。
              if (prism.ViewScope.isMobileOf(context)) ...[
                Text(
                  l10n.tabSummary,
                  style: TextStyle(
                    fontFamily: EchoFonts.serif,
                    fontFamilyFallback: EchoFonts.serifFallback,
                    fontSize: 22,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 12),
              ],
              // 日 / 周视图切换（SegmentedControl，UI.md §4.4；默认日视图）。
              prism.SegmentedControl<bool>(
                segments: [(false, l10n.sumDailyView), (true, l10n.sumWeeklyView)],
                value: _weekMode,
                onChanged: (week) {
                  EchoLog.info('界面', '总结页切换到${week ? '本周回响' : '日总结'}视图');
                  setState(() => _weekMode = week);
                },
              ),
              const SizedBox(height: 12),
              if (_weekMode)
                _WeeklyBody(
                  weekStart: weekStartOf(day),
                  generating: _generatingWeek,
                  generateError: _weekGenerateError,
                  onGenerate: () => _generateWeek(weekStartOf(day)),
                )
              else ...[
                // 日期只保留 DateSwitcher 一处（原 SummaryDayHeader 与其重复）。
                DateSwitcher(day: day),
                const SizedBox(height: 12),
                if (_isScopedTo(day, _generatingDay))
                  _GeneratingSteps(step: _step, clipCount: confirmedClips.length)
                else ...[
                  const _LlmKeyHint(),
                  summaryAsync.when(
                    loading: () => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: prism.ActivityIndicator(size: 24, semanticLabel: l10n.loading),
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
            ],
          ),
        ),
      ),
    );
  }
}

/// 周视图：本周回响。展示该周各天有无日总结 + 已有的周总结 markdown +
/// 「生成 / 重新生成本周回响」按钮（只在用户点击时发生）。
final class _WeeklyBody extends ConsumerWidget {
  const _WeeklyBody({
    required this.weekStart,
    required this.generating,
    required this.generateError,
    required this.onGenerate,
  });

  final DateTime weekStart;
  final bool generating;
  final String? generateError;
  final VoidCallback onGenerate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final scheme = prism.ColorScheme.of(context);
    final weeklyAsync = ref.watch(weeklySummaryOfProvider(weekStart));
    ref.listen(weeklySummaryOfProvider(weekStart), (_, next) {
      if (next.hasError) {
        EchoLog.error(
          '页面',
          '总结页读取周总结失败（${formatDayLabel(weekStart)} 起）',
          next.error,
          next.stackTrace,
        );
      }
    });
    final days = List.generate(7, (i) => weekStart.add(Duration(days: i)));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.sumWeeklyTitle(formatWeekRange(weekStart)),
          style: prism.AppTextStyle.title3.of(context),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.sumWeeklyDesc,
          style: prism.AppTextStyle.footnote.of(context).copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        // 本周各天打点：有日总结 = 蓝小点，无 = 空心点（安静、不喧宾夺主）。
        Row(
          children: [for (final d in days) Expanded(child: _WeeklyDayDot(day: d))],
        ),
        const SizedBox(height: 16),
        if (generateError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              userFacingError(generateError!),
              style: prism.AppTextStyle.callout.of(context).copyWith(color: scheme.error),
            ),
          ),
        weeklyAsync.when(
          loading: () => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: prism.ActivityIndicator(size: 24, semanticLabel: l10n.loading),
            ),
          ),
          error: (error, _) => Center(child: Text('${l10n.loadFailed}: $error')),
          data: (weekly) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (weekly != null && weekly.markdown.isNotEmpty)
                // 与日总结同一套显式配色的衬线 Markdown 渲染（M5），行宽 680。
                _markdownHost(
                  context,
                  markdown: weekly.markdown,
                  key: const Key('weekly-summary-markdown'),
                )
              else
                Text(
                  l10n.sumWeeklyEmpty,
                  style: prism.AppTextStyle.caption1
                      .of(context)
                      .copyWith(color: scheme.onSurfaceVariant),
                ),
              const SizedBox(height: 16),
              // 生成中禁用（onPressed null ↔ 非 null 切换，既有语义；BACKLOG
              // prism 按钮 disabled 翻转脆弱点由 pumpPage 壳测试规避）。
              prism.FilledButton.icon(
                key: const Key('generate-weekly'),
                onPressed: generating ? null : onGenerate,
                icon: generating
                    ? prism.ActivityIndicator(size: 14, semanticLabel: l10n.loading)
                    : const Icon(LucideIcons.feather, size: 14),
                label: Text(
                  generating
                      ? l10n.sumWeeklyGenerating
                      : (weekly == null ? l10n.sumWeeklyGenerate : l10n.sumWeeklyRegenerate),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 周内某天：查该天有无日总结，有则蓝实心小点。
final class _WeeklyDayDot extends ConsumerWidget {
  const _WeeklyDayDot({required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = prism.ColorScheme.of(context);
    final hasDaily = ref
        .watch(summaryOfDayProvider(day))
        .maybeWhen(data: (s) => s != null && s.markdown.isNotEmpty, orElse: () => false);
    return Column(
      children: [
        Text(
          // 周一=1…周日=7；中文用「一二…日」，英文按 locale 首字符。
          _weekdayLabel(context, day.weekday),
          style: prism.AppTextStyle.caption2.of(context).copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 4),
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            // 自绘件透明底（本文件不 import material，Colors 不在 widgets 导出）。
            color: hasDaily ? scheme.primary : const Color(0x00000000),
            border: Border.all(color: hasDaily ? scheme.primary : scheme.outlineVariant),
          ),
        ),
      ],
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
    final configured = ref.watch(llmConfiguredProvider).value ?? true;
    if (configured) {
      return const SizedBox.shrink();
    }
    final l10n = context.l10n;
    final scheme = prism.ColorScheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        key: const Key('llm-key-hint'),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: scheme.primary.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: scheme.primary.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.llmKeyMissingTitle,
              style: prism.AppTextStyle.body.of(context, emphasized: true),
            ),
            const SizedBox(height: 2),
            Text(
              l10n.llmKeyMissingBody,
              style: prism.AppTextStyle.callout
                  .of(context)
                  .copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            prism.OutlinedButton(
              key: const Key('go-llm-settings'),
              onPressed: () {
                EchoLog.info('界面', '总结页点击「去配置大模型」');
                openSettingsEntry(context, section: SettingsGroupId.llm);
              },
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
              style: prism.AppTextStyle.callout
                  .of(context)
                  .copyWith(color: prism.ColorScheme.of(context).error),
            ),
          ),
        body,
      ],
    );
  }
}

/// 把异常文本变成用户语言：委托 [sanitizeSummaryError]（504 网关 HTML 等
/// 技术垃圾归一为人话，见 services/summary_error_sanitizer.dart）。
String userFacingError(String raw) => sanitizeSummaryError(raw);

/// 有片段、但一段都没确认：引导去归置，而不是说「没录到对话」。
final class _PendingNeedsDecision extends StatelessWidget {
  const _PendingNeedsDecision({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = prism.ColorScheme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Center(
        child: Column(
          children: [
            Icon(LucideIcons.layers, size: 26, color: scheme.outline),
            const SizedBox(height: 12),
            Text(l10n.sumPendingClipsTitle(count), style: prism.AppTextStyle.title3.of(context)),
            const SizedBox(height: 4),
            Text(
              l10n.sumPendingClipsBody,
              textAlign: TextAlign.center,
              style: prism.AppTextStyle.callout
                  .of(context)
                  .copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            prism.OutlinedButton(
              key: const Key('go-sort-from-summary'),
              onPressed: () {
                EchoLog.info('界面', '总结页点击「去归置」');
                ProviderScope.containerOf(context)
                    .read(currentTabIndexProvider.notifier)
                    .set(BranchIndex.sort);
              },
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
    final scheme = prism.ColorScheme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Center(
        child: Column(
          children: [
            Icon(LucideIcons.feather, size: 26, color: scheme.outline),
            const SizedBox(height: 12),
            Text(
              onlyTrashed ? l10n.sumOnlyTrashedTitle : l10n.sumEmptyTitle,
              style: prism.AppTextStyle.title3.of(context),
            ),
            const SizedBox(height: 4),
            Text(
              onlyTrashed ? l10n.sumOnlyTrashedBody : l10n.sumEmptyBody,
              textAlign: TextAlign.center,
              style: prism.AppTextStyle.callout
                  .of(context)
                  .copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            prism.OutlinedButton(
              key: const Key('back-to-today'),
              onPressed: () {
                EchoLog.info('界面', '总结页点击「回今天」');
                ProviderScope.containerOf(context)
                    .read(currentTabIndexProvider.notifier)
                    .set(BranchIndex.today);
              },
              child: Text(l10n.sumBackToToday),
            ),
          ],
        ),
      ),
    );
  }
}

/// LLM 配置 watch 流（footer 目标接口用；本文件私有）。
final _llmConfigWatchProvider = StreamProvider<LlmConfigFile>((ref) {
  final repo = ref.watch(llmConfigRepositoryProvider);
  return repo.watch();
});

/// footer 目标接口：总结指派的「模型 @ host」；未指派 / 供应商停用给 null
///（显示 '-'：停用供应商不该在 footer 装作可用）。
({String model, String host})? _assignedTarget(LlmConfigFile? file) {
  if (file == null) {
    return null;
  }
  final provider = file.providerById(file.assignments.summaryProviderId);
  final modelId = file.assignments.summaryModelId;
  if (provider == null || !provider.enabled || modelId.isEmpty) {
    return null;
  }
  final host = Uri.tryParse(provider.baseUrl)?.host ?? '';
  return (model: modelId, host: host);
}

/// 待生成：左列参与片段清单 + 蓝主按钮；右列隐私面板。
final class _PendingBody extends ConsumerWidget {
  const _PendingBody({required this.clips, required this.onGenerate, this.isToday = true});

  final List<Recording> clips;
  final VoidCallback onGenerate;

  /// 历史日期补生成时按钮文案不同（「补生成这天的总结」）。
  final bool isToday;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final scheme = prism.ColorScheme.of(context);
    // 目标接口从 LLM 供应商域配置取：指派供应商的 baseUrl host + 指派模型名
    //（旧设置字段已迁 llm.json，这里不再读 settings.llmBaseUrl/llmModel）。
    final llmFile = ref.watch(_llmConfigWatchProvider).value;
    final assigned = _assignedTarget(llmFile);
    final host = assigned?.host ?? '';
    final model = assigned?.model ?? '';

    final left = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text.rich(
            TextSpan(
              text: l10n.sumWillSend(clips.length),
              style: prism.AppTextStyle.callout
                  .of(context)
                  .copyWith(color: scheme.onSurfaceVariant),
              children: [
                TextSpan(
                  text: l10n.sumYourLlmSuffix,
                  style: TextStyle(color: scheme.onSurface, fontWeight: FontWeight.w600),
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
            prism.FilledButton.icon(
              key: const Key('generate-now'),
              onPressed: onGenerate,
              icon: const Icon(LucideIcons.feather, size: 14),
              label: Text(isToday ? l10n.sumGenerate : l10n.sumGenerateForDay),
            ),
          ],
        ),
      ],
    );

    final right = _PrivacyPanel(
      clips: clips,
      footer: Text(
        l10n.sumTargetLlm(model.isEmpty ? '-' : model, host.isEmpty ? '-' : host),
        style: _panelFooterStyle(context),
      ),
    );

    return _SumGrid(left: left, right: right);
  }
}

/// 生成中：三步 sum-steps（完成=青瓷✓圈、当前=蓝圈、未到=灰圈）。
final class _GeneratingSteps extends StatelessWidget {
  const _GeneratingSteps({required this.step, required this.clipCount});

  final int step;
  final int clipCount;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = prism.ColorScheme.of(context);
    final dark = prism.Theme.brightnessOf(context) == Brightness.dark;
    // 青瓷 = 监听/确认语义，页面显式色（UI.md §2.2a）。
    final jade = dark ? EchoColors.jade : EchoColors.jadeDeep;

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
                  color: done ? jade : (running ? scheme.primary : scheme.outlineVariant),
                  width: 1.5,
                ),
              ),
              alignment: Alignment.center,
              child: done
                  ? Text(
                      '✓',
                      style: prism.AppTextStyle.caption2
                          .of(context)
                          .copyWith(color: jade, height: 1),
                    )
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
                  style: prism.AppTextStyle.callout.of(context).copyWith(color: color),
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
                  prism.ActivityIndicator(size: 16, semanticLabel: l10n.loading),
                  const SizedBox(width: 10),
                  Text(
                    l10n.sumGenerating,
                    style: prism.AppTextStyle.body.of(context, emphasized: true),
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

/// gpt_markdown 显式配色接线（M5，TECH §3.4 / UI.md §4.10）。
///
/// Prism 树下无 Material Theme 祖先，`GptMarkdownThemeData.of` 会落到
/// Material 回落主题（紫色 M3）。这里用 `GptMarkdownTheme`（gpt_markdown
/// 1.3.4 的 InheritedWidget，theme.dart 已核实）显式包一层，配色字段逐项
/// 接 Prism ColorScheme 与 AppTextStyle：标题/正文 onSurface 系、代码块
/// 等宽（JetBrains Mono）、链接蓝（亮色 recordingInk 档保对比度）、引用
/// onSurfaceVariant；正文衬线
/// （Noto Serif SC）在此落地。日/周两处同法。
Widget _markdownHost(BuildContext context, {required String markdown, required Key key}) {
  final scheme = prism.ColorScheme.of(context);
  final dark = prism.Theme.brightnessOf(context) == Brightness.dark;
  // 正文基底：Prism body 层级 + 衬线 + 1.8 行高（既有样式语义），显式接
  // onSurface——gpt_markdown 段落文字走 GptMarkdown 的 `style` 参数。
  final bodyStyle = prism.AppTextStyle.body
      .of(context)
      .copyWith(
        color: scheme.onSurface,
        fontFamily: EchoFonts.serif,
        fontFamilyFallback: EchoFonts.serifFallback,
        height: 1.8,
      );
  final themeData = GptMarkdownThemeData(
    brightness: dark ? Brightness.dark : Brightness.light,
    // 高亮/选中底色：onSurface 淡档（不落 M3 紫）。
    highlightColor: scheme.onSurfaceVariant.withValues(alpha: 0.2),
    h1: prism.AppTextStyle.largeTitle.of(context).copyWith(color: scheme.onSurface),
    h2: prism.AppTextStyle.title1.of(context).copyWith(color: scheme.onSurface),
    h3: prism.AppTextStyle.pageTitle.of(context).copyWith(color: scheme.onSurface),
    h4: prism.AppTextStyle.title2.of(context).copyWith(color: scheme.onSurface),
    h5: prism.AppTextStyle.title3.of(context).copyWith(color: scheme.onSurface),
    h6: prism.AppTextStyle.headline.of(context).copyWith(color: scheme.onSurface),
    hrLineColor: scheme.outline,
    // 链接 = 蓝文本：亮色走 recordingInk 档（§2.4#6，scheme.primary 对
    // 暖纸 3.18:1 不达正文 AA），暗色用 recording 本色。
    linkColor: dark ? EchoColors.recording : EchoColors.recordingInk,
    linkHoverColor: dark ? scheme.primaryFixedDim : scheme.primaryContainer,
    inlineCode: InlineCodeStyle(
      // 行内代码：等宽 + onSurface 系显式色（不落 M3 默认 chip 底）。
      fontFamily: EchoFonts.mono,
      fontFamilyFallback: EchoFonts.monoFallback,
      color: scheme.onSurface,
      backgroundColor: scheme.surfaceContainerHigh,
      borderColor: scheme.outlineVariant,
    ),
    styleSheet: GptMarkdownStyleSheet(
      blockQuote: BlockQuoteStyle(
        barColor: scheme.outline,
        textStyle: bodyStyle.copyWith(color: scheme.onSurfaceVariant),
      ),
      codeBlock: CodeBlockStyle(
        backgroundColor: scheme.surfaceContainerHigh,
        borderColor: scheme.outlineVariant,
        textColor: scheme.onSurface,
        // 应用自带 JetBrains Mono（fontFamilyPackage 留空 → 走应用资产，
        // 见 gpt_markdown InlineCodeStyle 的 fontFamily/package 语义）。
        fontFamily: EchoFonts.mono,
      ),
      // 环 13 删桥前硬门槛（BACKLOG P2）：checkbox/table/alert 三项显式色，
      // 删 Material 桥后不落 fallback M3 紫、不出现库默认绿/橙（§2.2a）。
      checkbox: CheckboxStyle(
        // 勾选 = 确认语义 → 青瓷族（UI.md §2.2a；亮色用 jadeDeep 深档保
        // 对比，暗色用 jade）。
        checkedColor: dark ? EchoColors.jade : EchoColors.jadeDeep,
        // 勾子与填充对比：亮色 jadeDeep 底用暖纸白，暗色 jade 底用夜墨。
        checkColor: dark ? EchoColors.night : EchoColors.paper,
        // 未勾描边 = 发丝线档，不落 M3 默认轮廓。
        uncheckedColor: scheme.outlineVariant,
      ),
      table: TableStyle(
        // 网格线显式接 outlineVariant（默认 onSurface，删桥后落 M3 紫黑）。
        borderColor: scheme.outlineVariant,
        borderWidth: 1,
        // 表头底与代码块同档（surfaceContainerHigh），不落 M3 最高容器档。
        headerBackground: scheme.surfaceContainerHigh,
        headerTextStyle: bodyStyle.copyWith(fontWeight: FontWeight.w600),
      ),
      // alert 判定（环 13 裁定）：tip 绿 0xFF1A7F37 / warning 橙 0xFF9A6700
      // 是 gpt_markdown 库默认固定绿/橙，出现在界面即触「界面不许出现库
      // 默认绿/橙」纪律（§2.2a）——按语义色通道显式映射，不保留库默认。
      alert: AlertStyle(
        // 中性说明 = 青灰族（slate/slateInk 明暗配对，同 status_badge 口径）。
        note: AlertStyle(color: dark ? EchoColors.slate : EchoColors.slateInk),
        // 积极建议 = 青瓷族（确认/成功语义，§2.2a）。
        tip: AlertStyle(color: dark ? EchoColors.jade : EchoColors.jadeDeep),
        // 重要提醒 = 蓝（§2.2a）：亮色走 recordingInk 档保正文 AA（primary
        // 即种子本色，对暖纸 3.18:1 不达标；UI.md §2.4#6）。
        important: AlertStyle(color: dark ? EchoColors.recording : EchoColors.recordingInk),
        // 警告/危险 = dangerInk 族（明暗配对 danger/dangerInk，§2.2a）。
        warning: AlertStyle(color: dark ? EchoColors.danger : EchoColors.dangerInk),
        caution: AlertStyle(color: dark ? EchoColors.danger : EchoColors.dangerInk),
      ),
    ),
  );
  return Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 680),
      child: SizedBox(
        width: double.infinity,
        child: GptMarkdownTheme(
          gptThemeData: themeData,
          child: GptMarkdown(key: key, markdown, style: bodyStyle),
        ),
      ),
    ),
  );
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
    final scheme = prism.ColorScheme.of(context);
    // 本地文件写失败时不能假装「已存至本机」。
    final savedPath = summary.localPath;

    final left = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 阅读行宽：Markdown 正文限制在舒适区间，宽屏不全宽拉满（M5 显式接线在
        // _markdownHost 内）。
        _markdownHost(context, markdown: summary.markdown, key: const Key('summary-markdown')),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            prism.OutlinedButton.icon(
              key: const Key('regenerate'),
              onPressed: () => _confirmRegenerate(context),
              icon: const Icon(LucideIcons.refreshCw, size: 18),
              label: Text(l10n.sumRegenerate),
            ),
            if (summary.feishuUrl != null)
              prism.OutlinedButton.icon(
                key: const Key('feishu-link'),
                onPressed: () => _showFeishuLink(context, summary.feishuUrl!),
                icon: const Icon(LucideIcons.link, size: 18),
                label: Text(l10n.openFeishu),
              ),
            Text(
              savedPath == null ? l10n.sumSavedDbOnly : l10n.sumSavedAt(savedPath),
              style: prism.AppTextStyle.caption2
                  .of(context)
                  .copyWith(
                    color: savedPath == null ? scheme.error : scheme.onSurfaceVariant,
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
    EchoLog.info('界面', '总结页请求重新生成（需确认覆盖）');
    final ok = await prism.showFloatingDialog<bool>(
      context: context,
      child: prism.AlertDialog(
        title: l10n.sumRegenerateConfirmTitle,
        actions: [
          prism.TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          prism.TextButton(
            key: const Key('confirm-regenerate'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.sumRegenerate),
          ),
        ],
        child: Text(l10n.sumRegenerateConfirmBody),
      ),
    );
    if (ok == true && context.mounted) {
      EchoLog.info('界面', '总结页确认重新生成');
      onGenerate();
    }
  }

  /// 飞书链接展示弹窗：Prism SelectableText 可选中复制，复制成功顶部 Banner
  /// 提示（info 中性级，UI.md §2.2a）。
  void _showFeishuLink(BuildContext context, String url) {
    final l10n = context.l10n;
    EchoLog.info('界面', '总结页打开飞书链接弹窗');
    prism.showFloatingDialog<void>(
      context: context,
      child: prism.AlertDialog(
        title: l10n.summaryLinkTitle,
        actions: [
          prism.TextButton(
            onPressed: () async {
              EchoLog.info('界面', '总结页复制飞书链接');
              await Clipboard.setData(ClipboardData(text: url));
              if (context.mounted) {
                prism.BannerHost.maybeOf(context)?.show(l10n.copied, level: prism.BannerLevel.info);
              }
            },
            child: Text(l10n.copyLink),
          ),
          prism.TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.close)),
        ],
        child: prism.SelectableText(url),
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
    final scheme = prism.ColorScheme.of(context);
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
            style: prism.AppTextStyle.caption2
                .of(context)
                .copyWith(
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
              style: prism.AppTextStyle.body.of(context, emphasized: true),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            speakers == null
                ? formatDuration(recording.duration)
                : '${context.l10n.speakerCount(speakers)} · ${formatDuration(recording.duration)}',
            style: prism.AppTextStyle.caption2
                .of(context)
                .copyWith(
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
/// 青瓷 = 监听/确认语义，页面显式色（UI.md §2.2a，不走 success 库绿）。
final class _PrivacyPanel extends ConsumerWidget {
  const _PrivacyPanel({required this.clips, required this.footer});

  final List<Recording> clips;
  final Widget footer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final scheme = prism.ColorScheme.of(context);
    final dark = prism.Theme.brightnessOf(context) == Brightness.dark;
    final settings = ref.watch(settingsProvider).value ?? const AppSettings();
    final jade = dark ? EchoColors.jade : EchoColors.jadeDeep;
    final danger = dark ? EchoColors.danger : EchoColors.dangerInk;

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
            style: prism.AppTextStyle.caption1.of(context).copyWith(color: yes ? jade : danger),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              label,
              style: prism.AppTextStyle.caption1
                  .of(context)
                  .copyWith(color: scheme.onSurfaceVariant, height: 1.5),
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
                  style: prism.AppTextStyle.footnote
                      .of(context, emphasized: true)
                      .copyWith(color: jade),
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

TextStyle _panelFooterStyle(BuildContext context) => prism.AppTextStyle.caption1
    .of(context)
    .copyWith(color: prism.ColorScheme.of(context).onSurfaceVariant, height: 1.7);
