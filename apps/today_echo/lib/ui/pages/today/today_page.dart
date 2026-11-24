/// 「今天」页：页头一行（衬线日期 + 日期切换小箭头 + 状态胶囊 + 总结按钮）+
/// 副标题 + 磁盘暂停横幅 + 过滤胶囊 + 内联监听状态卡 + 当天时间线（LiveCard
/// 置顶 + ClipCard 依次排）+ 隐私说明。宽屏也是单列（内容 max-width ~720 居中），
/// 与原型 screens-today.jsx 的 TodayScreen 同构。
///
/// 环 5 起全 Prism：页头日期/切换箭头 = prism.IconButton / PressSurface；
/// 状态胶囊与警示横幅为自绘显式语义色（琥珀/青瓷/灰，UI.md §2.2a）；
/// 过滤胶囊 = prism.Chip 系（排序胶囊显示当前态）；总结按钮 = FilledButton。
library;

import 'dart:async';
import 'dart:io' show Platform;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../../l10n/app_localizations.dart';
import '../../models/models_page.dart';
import '../../pages/settings/settings_dialog.dart';
import '../../pages/settings/settings_sections.dart';
import '../../providers/nav_providers.dart';
import '../../providers/providers.dart';
import '../../providers/ui_prefs_provider.dart';
import '../../theme/theme.dart';
import '../../widgets/format.dart';
import '../../widgets/live_waveform.dart';
import '../../widgets/page_layout.dart';
import '../../widgets/triage_badge.dart';
import 'calendar_panel.dart';
import 'clip_card.dart';
import 'recording_status_card.dart';

/// 打开设置的统一入口：桌面宽屏弹设置弹窗（可直达 [section] 分组），
/// Android / 窄屏切 settings Tab（URL 路由退役后不再 push 路由，
/// TECH §2.2.1）。
/// （磁盘阈值横幅的「去调整」与总结页「去配置」共用。）
void openSettingsEntry(BuildContext context, {SettingsGroupId? section}) {
  if (Platform.isMacOS && isWideContent(context)) {
    showSettingsDialog(context, initialSection: section);
  } else {
    ProviderScope.containerOf(context)
        .read(currentTabIndexProvider.notifier)
        .set(BranchIndex.settings);
  }
}

/// 时间线过滤维度（原型 TodayScreen 的 filter state）。
enum _TodayFilter { all, ok, pending, trash }

/// 首页。
final class TodayPage extends ConsumerStatefulWidget {
  const TodayPage({super.key});

  @override
  ConsumerState<TodayPage> createState() => _TodayPageState();
}

final class _TodayPageState extends ConsumerState<TodayPage> {
  _TodayFilter _filter = _TodayFilter.all;
  // 时间线排序：默认「最近在前」（最新片段置顶），可切回正序（早 → 晚）。
  bool _latestFirst = true;
  Timer? _midnightTicker;

  @override
  void initState() {
    super.initState();
    // 跨午夜：App 常驻时「今天」页不能一直停在昨天。
    _midnightTicker = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) {
        ref.read(selectedDayProvider.notifier).rollToTodayIfFollowing();
      }
    });
  }

  @override
  void dispose() {
    _midnightTicker?.cancel();
    super.dispose();
  }

  bool _matches(Recording recording) => switch (_filter) {
    // 「全部」不含最近删除：判为「不是正事」的片段当天时间线不再出现，
    // 只能在「最近删除」过滤（或归置页）里看到（原型同此语义）。
    _TodayFilter.all => recording.triage != TriageStatus.rejected,
    _TodayFilter.ok => recording.triage == TriageStatus.confirmed,
    _TodayFilter.pending => recording.triage == TriageStatus.pending,
    _TodayFilter.trash => recording.triage == TriageStatus.rejected,
  };

  @override
  Widget build(BuildContext context) {
    final day = ref.watch(selectedDayProvider);
    final recordingsAsync = ref.watch(recordingsOfDayProvider(day));
    final status = ref.watch(recorderStatusProvider).value ?? RecorderStatus.stopped;
    // 计数只算「这一天」：全局累计数会在用几天后与副标题对不上。
    final confirmedCount = ref.watch(confirmedCountOfDayProvider(day)).value ?? 0;
    final pendingCount = ref.watch(pendingCountOfDayProvider(day)).value ?? 0;
    // 实时内容（状态胶囊、监听状态卡、正在录制卡）只属于「今天」：
    // 切到历史日期时录音还在后台跑，但页面上不再显示实时元素（原型语义）。
    final isToday = _isToday(day);

    final timeline = recordingsAsync.when(
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: prism.ActivityIndicator(semanticLabel: '正在加载'),
        ),
      ),
      error: (error, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('${AppLocalizations.of(context)!.loadFailed}: $error'),
        ),
      ),
      data: (list) => _Timeline(
        recordings: [
          for (final recording in list)
            if (_matches(recording)) recording,
        ],
        status: status,
        isToday: isToday,
        latestFirst: _latestFirst,
      ),
    );

    // 页面主体：与原型 TodayScreen 同序——页头 → 副标题 → 横幅 → 过滤 →
    // 状态卡 → 时间线。宽屏也是单列（原型 macOS 主窗口内容区就是一列
    // 时间线，max-width ~720 视觉居中），不再做「左状态栏 + 右时间轴」双栏。
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _TodayHead(
          day: day,
          status: status,
          confirmedCount: confirmedCount,
          isToday: isToday,
          onPrevDay: () => ref.read(selectedDayProvider.notifier).shift(-1),
          onNextDay: () => ref.read(selectedDayProvider.notifier).shift(1),
          onPickDate: _openCalendar,
        ),
        const SizedBox(height: 4),
        Text(
          AppLocalizations.of(context)!.todaySubConfirmed(confirmedCount, pendingCount),
          style: prism.AppTextStyle.subheadline
              .of(context)
              .copyWith(color: prism.ColorScheme.of(context).onSurfaceVariant),
        ),
        if (isToday) ...[const SizedBox(height: 2), const _StreakLine()],
        if (isToday && status.phase == RecorderPhase.paused && status.pauseReason != null) ...[
          const SizedBox(height: 12),
          _PauseBanner(reason: status.pauseReason!),
        ] else
          // 降噪在片段录完后进行（见 PRODUCT.md 录音链路）：没有「降噪预热
          // 未就绪 / 暂不录音」的等待态，因此这里不展示 denoiseBannerTitle。
          const SizedBox.shrink(),
        const SizedBox(height: 16),
        _FilterChips(
          selected: _filter,
          onSelected: (f) => setState(() => _filter = f),
          latestFirst: _latestFirst,
          onToggleOrder: () => setState(() => _latestFirst = !_latestFirst),
        ),
        const SizedBox(height: 16),
        // 监听状态卡只属于「今天」；历史日期不显示实时状态（录音仍在后台）。
        if (isToday) ...[const RecordingStatusCard(), const SizedBox(height: 12)],
        timeline,
        const SizedBox(height: 24),
        // 底部隐私说明（原型 .count-line）。
        Text(
          AppLocalizations.of(context)!.privacyNote,
          style: prism.AppTextStyle.caption1
              .of(context)
              .copyWith(color: prism.ColorScheme.of(context).onSurfaceVariant),
        ),
        const SizedBox(height: 16),
      ],
    );

    return SafeArea(
      child: PageFrame(
        // 原型今天页内容区 max-width ~720，宽屏居中，两侧留白。
        maxWidth: 720,
        child: PagePadding(child: ListView(children: [content])),
      ),
    );
  }

  static bool _isToday(DateTime day) {
    final now = DateTime.now();
    return day.year == now.year && day.month == now.month && day.day == now.day;
  }

  /// 打开「选择日期」日历；选中后写回 selectedDayProvider 跳转
  /// （取消 / 点对话框外部返回 null，不跳转，面板随 pop 关闭）。
  Future<void> _openCalendar() async {
    final picked = await showEchoCalendarDialog(
      context,
      selectedDay: ref.read(selectedDayProvider),
    );
    if (picked != null && mounted) {
      ref.read(selectedDayProvider.notifier).set(picked);
    }
  }
}

// ---------------------------------------------------------------------------
// 页头：衬线日期 + 状态胶囊 + 「总结今天」主按钮（原型 .today-head）。
// ---------------------------------------------------------------------------

final class _TodayHead extends StatelessWidget {
  const _TodayHead({
    required this.day,
    required this.status,
    required this.confirmedCount,
    required this.isToday,
    required this.onPrevDay,
    required this.onNextDay,
    required this.onPickDate,
  });

  final DateTime day;
  final RecorderStatus status;
  final int confirmedCount;

  /// 状态胶囊（录制中/监听中…）是实时状态，只在查看「今天」时显示。
  final bool isToday;
  final VoidCallback onPrevDay;
  final VoidCallback onNextDay;

  /// 点大号衬线日期弹出日历（选择日期跳转）。
  final VoidCallback onPickDate;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    // 页头（原型 .today-head：日期/胶囊左、按钮推到行尾，flex-wrap 兜底）。
    // 关键结构：ConstrainedBox(minWidth: 可用宽) 让 min Row 至少撑满一行，
    // spaceBetween 把按钮推到行尾；FittedBox 在 1× 时子级恰好等于可用宽、
    // 缩放比为 1（日期不缩小），只有内容超宽（textScaler 2.0）才整体收缩。
    // 不能用定宽 SizedBox（会恒定缩小）也不能用 Spacer（FittedBox 子级
    // 约束无界，flex 会报 unbounded 断言）。
    return LayoutBuilder(
      builder: (context, constraints) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: constraints.maxWidth),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // 左簇：小箭头 + 大号衬线日期（原型 .today-head .date）+ 状态胶囊。
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  prism.IconButton(
                    tooltip: l10n.prevDay,
                    onPressed: onPrevDay,
                    icon: const Icon(LucideIcons.chevronLeft, size: 18, semanticLabel: 'prev'),
                  ),
                  // 大号衬线日期 =「选择日期」的锚点（tooltip 提示可点）。
                  // 按压反馈走 Prism tint（PressSurface 自带焦点环与命中区）。
                  prism.Tooltip(
                    message: l10n.pickDate,
                    child: prism.PressSurface(
                      // 字面透明（本文件不 import material，Colors 不在
                      // widgets 导出；样张页同口径）。
                      fill: const Color(0x00000000),
                      shape: prism.AppShape.all(prism.AppCorner.sm),
                      look: prism.PressLook.tint,
                      // 触控下限 44×44（UI.md §6；FittedBox 只缩不放）。
                      minimum: const BoxConstraints(minWidth: 44, minHeight: 44),
                      onPressed: onPickDate,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                        child: Text(
                          l10n.todayHeadDate(day.month, day.day),
                          // 页头大标题走衬线页面级显式样式（UI.md §2.3）。
                          style: TextStyle(
                            fontFamily: EchoFonts.serif,
                            fontFamilyFallback: EchoFonts.serifFallback,
                            fontSize: 22,
                            height: 1.3,
                            fontWeight: FontWeight.w600,
                            color: scheme.onSurface,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                  ),
                  prism.IconButton(
                    tooltip: l10n.nextDay,
                    onPressed: onNextDay,
                    icon: const Icon(LucideIcons.chevronRight, size: 18, semanticLabel: 'next'),
                  ),
                  const SizedBox(width: 12),
                  // 状态胶囊是实时状态：切到历史日期时隐藏（录音仍在后台）。
                  if (isToday) _StatusPill(status: status),
                ],
              ),
              prism.FilledButton(
                key: const Key('summary-today'),
                // 切到总结 Tab（P2-2，2026-11-24）：与归置/搜索入口语义统一
                // 为 Tab 切换——总结页只有 Tab 内一个实例，页内「去归置/
                // 返回今天」切 Tab 即生效（push 独立实例时按钮在卡片底下
                // 切换、用户看不到变化）。selectedDayProvider 两页共用，
                // 总结 Tab 显示的就是当前所看日期的总结，语义不变。
                onPressed: () =>
                    ProviderScope.containerOf(context)
                        .read(currentTabIndexProvider.notifier)
                        .set(BranchIndex.summary),
                child: Text(
                  // 历史日期不再写「总结今天」：那天的按钮是看/补生成那天的总结。
                  !isToday
                      ? l10n.viewDaySummary
                      : confirmedCount > 0
                      ? l10n.todaySummaryButton(confirmedCount)
                      : l10n.todaySummaryButtonNoCount,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 连续记录行（今日页副标题下的低调一行）。
///
/// 数据源同日历打点（recordedDaysOfMonth 按月聚合，computeRecordingStreak
/// 跨月并批）；数字用等宽 tabular figures（§3.4）。安静处理：N=0 时不显示
/// （不空占位、不指责），有记录时才给这行小字。今天没录不重置计数——
/// 今天还没过完，显示的是「从今天或昨天往前数」的值。
final class _StreakLine extends ConsumerWidget {
  const _StreakLine();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final streak = ref.watch(streakDaysProvider(today)).value ?? 0;
    if (streak <= 0) {
      return const SizedBox.shrink();
    }
    return Row(
      key: const Key('today-streak'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(LucideIcons.flame, size: 13, color: scheme.onSurfaceVariant),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            l10n.todayStreakDays(streak),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: prism.AppTextStyle.caption1
                .of(context)
                .copyWith(
                  color: scheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
          ),
        ),
      ],
    );
  }
}

/// 监听状态胶囊（原型 .pill）：录制=琥珀、监听=青瓷、暂停/停止=灰。
/// 自绘显式语义色（UI.md §2.2a）：琥珀 = primary 族 Ink 档、青瓷 = jade 族、
/// 灰 = onSurfaceVariant。
final class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final RecorderStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    final dark = prism.Theme.brightnessOf(context) == Brightness.dark;
    final (String label, Color fg) = switch (status.phase) {
      // 复用 LiveBadge 的完整文案（录制中 · 实时转写），与原型 pill.rec 一致。
      RecorderPhase.recording => (
        l10n.statusLive,
        dark ? EchoColors.recording : EchoColors.recordingInk,
      ),
      RecorderPhase.listening => (
        l10n.recorderListening,
        dark ? EchoColors.jade : EchoColors.jadeDeep,
      ),
      RecorderPhase.paused => (l10n.recorderPaused, scheme.onSurfaceVariant),
      RecorderPhase.stopped => (l10n.recorderStopped, scheme.onSurfaceVariant),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 3),
      decoration: BoxDecoration(
        color: fg.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
          ),
          const SizedBox(width: 7),
          // Flexible：胶囊被 Wrap 压缩时先省略文案，行不溢出。
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: prism.AppTextStyle.caption2.of(context).copyWith(color: fg),
            ),
          ),
        ],
      ),
    );
  }
}

/// 暂停横幅：按真实原因给不同标题、说明与出口（磁盘 / 权限 / 模型 / 其他）。
///
/// 以前所有 paused 都显示「剩余空间不足」，麦克风被拒、模型缺失也会被误报。
final class _PauseBanner extends ConsumerWidget {
  const _PauseBanner({required this.reason});

  final String reason;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final lower = reason.toLowerCase();
    final isDisk = reason.contains('磁盘') || reason.contains('空间');
    final isPermission =
        reason.contains('麦克风') || reason.contains('权限') || lower.contains('permission');
    final isModel = reason.contains('模型') || reason.contains('降噪') || reason.contains('vad');

    if (isDisk) {
      return _WarnBanner(
        icon: LucideIcons.hardDrive,
        title: l10n.diskBannerTitle,
        // 产品行为已兑现「自动恢复」，文案与实现一致。
        body: l10n.diskBannerBody,
        actionLabel: l10n.goAdjustThreshold,
        onAction: () => openSettingsEntry(context),
      );
    }
    if (isPermission) {
      return _WarnBanner(
        icon: LucideIcons.micOff,
        title: l10n.micPausedTitle,
        // 文案已写明「到系统设置里允许麦克风」：被拒后系统不会再弹框，
        // 这里给「重试」让用户在设置里打开后立即重开监听。
        body: l10n.micPausedBody,
        actionLabel: l10n.retry,
        onAction: () => ref.read(recorderControllerProvider).startListening(),
      );
    }
    if (isModel) {
      return _WarnBanner(
        icon: LucideIcons.cpu,
        title: l10n.modelPausedTitle,
        body: l10n.modelPausedBody,
        actionLabel: l10n.goModels,
        onAction: () =>
            Navigator.of(context)
                .push(prism.CardPageRoute<void>(builder: (_) => const ModelsPage())),
      );
    }
    return _WarnBanner(
      icon: LucideIcons.circlePause,
      title: l10n.pausedBannerTitle,
      body: reason,
      actionLabel: l10n.retry,
      onAction: () => ref.read(recorderControllerProvider).startListening(),
    );
  }
}

/// 警示横幅（原型 .banner.warn）：琥珀描边块 + 图标 + 标题/正文 + 可选按钮。
/// 琥珀 = primary 族（scheme 角色），图标/文字用 Ink 档保亮色对比度。
final class _WarnBanner extends StatelessWidget {
  const _WarnBanner({
    required this.icon,
    required this.title,
    required this.body,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String body;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final scheme = prism.ColorScheme.of(context);
    final dark = prism.Theme.brightnessOf(context) == Brightness.dark;
    final accent = dark ? EchoColors.recording : EchoColors.recordingInk;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: accent),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: prism.AppTextStyle.body.of(context).copyWith(fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: prism.AppTextStyle.caption1
                      .of(context)
                      .copyWith(color: scheme.onSurfaceVariant),
                ),
                if (actionLabel != null) ...[
                  const SizedBox(height: 8),
                  prism.OutlinedButton(
                    key: const Key('go-settings'),
                    onPressed: onAction,
                    child: Text(actionLabel!),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 过滤胶囊行（原型 .filters / .fchip）。
// ---------------------------------------------------------------------------

final class _FilterChips extends StatelessWidget {
  const _FilterChips({
    required this.selected,
    required this.onSelected,
    required this.latestFirst,
    required this.onToggleOrder,
  });

  final _TodayFilter selected;
  final ValueChanged<_TodayFilter> onSelected;

  /// 时间线排序当前态（true = 最近在前）；chip 显示现值，点击翻转。
  final bool latestFirst;
  final VoidCallback onToggleOrder;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final filter in _TodayFilter.values)
          prism.Chip(
            key: Key('filter-${filter.name}'),
            label: switch (filter) {
              _TodayFilter.all => l10n.todayFilterAll,
              _TodayFilter.ok => l10n.todayFilterOk,
              _TodayFilter.pending => l10n.todayFilterPending,
              _TodayFilter.trash => l10n.todayFilterTrash,
            },
            selected: filter == selected,
            onPressed: () => onSelected(filter),
          ),
        // 排序胶囊显示当前态（最近在前/最早在前），点击翻转。
        prism.Chip(
          key: const Key('toggle-order'),
          label: latestFirst ? l10n.todayOrderLatest : l10n.todayOrderEarliest,
          selected: false,
          onPressed: onToggleOrder,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// 时间线：正在录制的 LiveClip 置顶 + 片段 ClipCard 列表（原型 .timeline）。
// ---------------------------------------------------------------------------

final class _Timeline extends StatelessWidget {
  const _Timeline({
    required this.recordings,
    required this.status,
    required this.isToday,
    required this.latestFirst,
  });

  final List<Recording> recordings;
  final RecorderStatus status;
  final bool isToday;

  /// true = 最近在前（默认）；false = 正序（早 → 晚）。
  final bool latestFirst;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    final live =
        isToday && status.phase == RecorderPhase.recording && status.segmentStartedAt != null;

    // 录制中即使当天还没有已保存的片段，也要显示「正在录制」卡。
    if (recordings.isEmpty && !live) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Center(
          child: Column(
            children: [
              Icon(LucideIcons.mic, size: 40, color: scheme.outline),
              const SizedBox(height: 8),
              Text(
                l10n.emptyDay,
                style: prism.AppTextStyle.subheadline
                    .of(context)
                    .copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (live) ...[_LiveClip(startedAt: status.segmentStartedAt!), const SizedBox(height: 12)],
        // 录制中的 LiveClip 永远置顶（进行中的事最要紧），排序只作用于已存片段。
        for (final recording in latestFirst ? recordings.reversed : recordings) ...[
          ClipCard(recording: recording),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

/// 正在录制的片段卡（原型 .clip.is-live / LiveClip）：琥珀描边块 + LiveBadge +
/// 等宽计时 + 实时波形 + 实时转写 TLine 流（partial 行提亮 + 打字光标）+
/// 说明行。数据来自引擎的流式识别（liveTranscript）；实时字幕模型未安装时
/// 无行、说明行改为补全指引；Demo 引擎用脚本模拟逐字。
final class _LiveClip extends ConsumerStatefulWidget {
  const _LiveClip({required this.startedAt});

  final DateTime startedAt;

  @override
  ConsumerState<_LiveClip> createState() => _LiveClipState();
}

/// 展示的最近转写行数上限：行数随片段时长无上限增长，只保留末尾若干行
/// （完整文字稿在片段详情页）；HUD 同理只取末尾两行。
const maxVisibleLines = 6;

final class _LiveClipState extends ConsumerState<_LiveClip> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    final dark = prism.Theme.brightnessOf(context) == Brightness.dark;
    final elapsed = DateTime.now().difference(widget.startedAt);
    final lines = ref.watch(liveTranscriptProvider).value ?? const <LiveUtterance>[];
    // 行数无上限（一个片段可以说很久）：只展示最近几行，完整文字稿在片段
    // 详情页；HUD 同理只取末尾两行。
    final visible = lines.length > maxVisibleLines
        ? lines.sublist(lines.length - maxVisibleLines)
        : lines;
    // 实时字幕模型未装（老安装未补全）且没有字幕行时，底部说明改为补全指引；
    // 已有行（demo 脚本 / 真实识别）则保持「正在实时转写」。
    final liveAsrReady = ref.watch(liveAsrReadyProvider).value ?? true;
    final showUnavailable = !liveAsrReady && visible.isEmpty;
    final accent = dark ? EchoColors.recording : EchoColors.recordingInk;
    return Container(
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.45)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(17, 13, 17, 15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  // 文字放大 200% 时时间先省略（LiveBadge 保持可见），行不
                  // 溢出；同时占满剩余空间把 LiveBadge 推到卡内右缘——
                  // 不要与 Spacer 并存（双 flex 对半分，徽标会悬在中间）。
                  child: Text(
                    formatClock(widget.startedAt),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: prism.AppTextStyle.caption1
                        .of(context)
                        .copyWith(
                          color: accent,
                          fontFamily: EchoFonts.mono,
                          fontFamilyFallback: EchoFonts.monoFallback,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                  ),
                ),
                const LiveBadge(),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(LucideIcons.clock, size: 12, color: accent),
                const SizedBox(width: 5),
                Text(
                  formatDuration(elapsed),
                  // 计时数字：等宽 + tabular，页面级显式样式（UI.md §2.3）。
                  style: TextStyle(
                    fontSize: 20,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                    color: accent,
                    fontFamily: EchoFonts.mono,
                    fontFamilyFallback: EchoFonts.monoFallback,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(height: 28, child: LiveWaveform()),
            // 实时转写行（原型 .tl-line）：等宽时间戳 + 说话人标签 + 文本，
            // 正在输出的 partial 行更亮、末尾光标闪烁（.caret blink）。
            if (visible.isNotEmpty) ...[
              const SizedBox(height: 10),
              for (var i = 0; i < visible.length; i++)
                _LiveTranscriptLine(line: visible[i], startedAt: widget.startedAt),
            ],
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(LucideIcons.mic, size: 13, color: scheme.onSurfaceVariant),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    showUnavailable ? l10n.liveTranscriptUnavailable : l10n.liveTranscribing,
                    style: prism.AppTextStyle.caption1
                        .of(context)
                        .copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// LiveClip 的实时转写一行（原型 TLine + .tl-line.partial）。
final class _LiveTranscriptLine extends StatelessWidget {
  const _LiveTranscriptLine({required this.line, required this.startedAt});

  final LiveUtterance line;

  /// 片段开始时刻（行内时间戳 = 片段开始 + 行偏移）。
  final DateTime startedAt;

  @override
  Widget build(BuildContext context) {
    final scheme = prism.ColorScheme.of(context);
    final speakerColor = EchoColors.speakerPalette[(line.speaker - 1).clamp(0, 4) % 5];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            formatClock(startedAt.add(line.start)),
            style: prism.AppTextStyle.caption2
                .of(context)
                .copyWith(
                  color: scheme.onSurfaceVariant,
                  fontFamily: EchoFonts.mono,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
          ),
          const SizedBox(width: 10),
          Container(
            margin: const EdgeInsets.only(top: 3),
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(5),
            ),
            child: Text(
              AppLocalizations.of(context)!.speakerLabel(line.speaker),
              style: prism.AppTextStyle.caption2
                  .of(context)
                  .copyWith(color: speakerColor, fontSize: 10.5),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  // partial 行用正文色（更亮），已定稿行用次级色（原型
                  // .tl-line.partial .txt 提亮的反向表达）。
                  TextSpan(
                    text: line.text,
                    style: TextStyle(
                      color: line.partial ? scheme.onSurface : scheme.onSurfaceVariant,
                    ),
                  ),
                  if (line.partial)
                    const WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: _BlinkingCaret(),
                    ),
                ],
              ),
              style: prism.AppTextStyle.caption1.of(context).copyWith(height: 1.75),
            ),
          ),
        ],
      ),
    );
  }
}

/// 打字光标（原型 .caret：1.5px 琥珀竖线 1.1s 闪烁）。
/// 「减少动态效果」时静止常亮（否则 pumpAndSettle / 测试永不结束）。
class _BlinkingCaret extends StatefulWidget {
  const _BlinkingCaret();

  @override
  State<_BlinkingCaret> createState() => _BlinkingCaretState();
}

class _BlinkingCaretState extends State<_BlinkingCaret> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final dark = prism.Theme.brightnessOf(context) == Brightness.dark;
    final caret = Container(
      width: 1.5,
      height: 14,
      margin: const EdgeInsets.only(left: 2),
      // 琥珀 = primary 族 Ink 档（UI.md §2.2a 显式色）。
      color: dark ? EchoColors.recording : EchoColors.recordingInk,
    );
    if (reduce) {
      return caret;
    }
    return FadeTransition(
      opacity: Tween<double>(
        begin: 1,
        end: 0,
      ).animate(CurvedAnimation(parent: _controller, curve: const Interval(0.55, 1.0))),
      child: caret,
    );
  }
}
