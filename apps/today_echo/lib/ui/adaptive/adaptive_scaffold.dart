/// 平台适配层：宽屏（≥ 840）用自绘行式侧边栏（原型 .side-nav），窄屏用底部
/// NavigationBar（原型 Android 底栏同构）。桌面宽屏下侧栏带头部品牌区与
/// 底部常驻隐私注记，是常驻主导航而不是手机的旋转。
/// 「归置」与「总结」行右侧带琥珀数字角标（待确认数 / 当天无总结时的已确认段数）。
/// 不用 NavigationRail——它强制「图标在上 label 在下」的胶囊形态，与原型的
/// 行式条目（15px 图标 + 文字同行，选中浅底圆角 + 琥珀图标）完全不同。
library;

import 'dart:io' show Platform;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../l10n/app_localizations.dart';
import '../pages/settings/settings_dialog.dart';
import '../providers/providers.dart';
import '../router.dart';
import '../theme/theme.dart';

/// 侧边栏布局的最小宽度。
const wideLayoutBreakpoint = 840.0;

/// 应用主框架：包裹 [StatefulNavigationShell]，按宽度选择侧栏或底栏。
final class AdaptiveScaffold extends ConsumerWidget {
  const AdaptiveScaffold({required this.shell, super.key});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    // 徽标计数（原型 .nbadge）：归置 tab=待确认数；总结 tab=已确认段数
    // （仅当天还没有总结时）。行序：今天 / 归置 / 总结 / 搜索 / 设置。
    final pendingCount = ref.watch(pendingCountProvider).value ?? 0;
    final confirmedCount = ref.watch(confirmedCountProvider).value ?? 0;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final hasTodaySummary =
        (ref.watch(summaryOfDayProvider(today)).value?.markdown ?? '').isNotEmpty;
    final badgeCounts = <int?>[
      null,
      pendingCount,
      hasTodaySummary ? null : confirmedCount,
      null,
      null,
    ];
    final destinations = [
      (icon: LucideIcons.mic, label: l10n.tabToday),
      (icon: LucideIcons.layers, label: l10n.tabSort),
      (icon: LucideIcons.feather, label: l10n.tabSummary),
      (icon: LucideIcons.search, label: l10n.tabSearch),
      (icon: LucideIcons.settings, label: l10n.tabSettings),
    ];
    final currentIndex = shell.currentIndex;

    // 目标图标：计数 > 0 时右侧加琥珀数字角标（tabular figures）。
    Widget navIcon(int index) {
      final icon = Icon(destinations[index].icon, semanticLabel: destinations[index].label);
      final count = badgeCounts[index];
      if (count == null || count <= 0) {
        return icon;
      }
      return Badge(
        backgroundColor: context.echo.accent,
        label: Text(
          '$count',
          style: TextStyle(
            color: context.echo.onAccent,
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        child: icon,
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final useRail = constraints.maxWidth >= wideLayoutBreakpoint;
        void goBranch(int index) =>
            shell.goBranch(index, initialLocation: index == shell.currentIndex);

        // 设置入口分流：桌面宽屏点侧栏「设置」弹弹窗（不走 /settings tab）；
        // Android / 窄屏保持 goBranch 进全屏设置页。
        void openSettings() {
          if (useRail && Platform.isMacOS) {
            showSettingsDialog(context);
          } else {
            goBranch(BranchIndex.settings);
          }
        }

        if (useRail) {
          final scheme = Theme.of(context).colorScheme;
          final palette = context.echo;
          final brandName = Localizations.localeOf(context).languageCode == 'en'
              ? AppIdentity.nameEn
              : AppIdentity.nameZh;
          return Scaffold(
            body: Row(
              children: [
                SafeArea(
                  child: Container(
                    width: 216,
                    // 中性底色：亮色暖纸（靠描边分层），暗色比夜底略浅半档，
                    // 不用 surfaceContainerLow 的 Material you 紫灰 tint。
                    color: palette.panel,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 20),
                        // 品牌区：audioWaveform 琥珀图标 + 衬线产品名（原型 .tl-row）。
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                          child: Row(
                            children: [
                              Icon(
                                LucideIcons.audioWaveform,
                                size: 20,
                                color: palette.accentOnSurface,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  brandName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: EchoFonts.serif,
                                    fontFamilyFallback: EchoFonts.serifFallback,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.02,
                                    color: scheme.onSurface,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        // 行式导航（原型 .side-nav）：图标 + 文字同行，行高 ~38，
                        // 选中 = 浅底圆角胶囊 + 琥珀图标；右侧琥珀数字角标。
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (var i = 0; i < destinations.length; i++)
                                _SideNavItem(
                                  key: Key('side-nav-${destinations[i].label}'),
                                  icon: destinations[i].icon,
                                  label: destinations[i].label,
                                  selected: i == currentIndex,
                                  badgeCount: badgeCounts[i],
                                  onTap: i == BranchIndex.settings
                                      ? openSettings
                                      : () => goBranch(i),
                                ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        // 底部常驻隐私注记（原型 .side-foot）：lock 图标 + 两行小字。
                        Padding(
                          padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
                          child: Container(
                            padding: const EdgeInsets.only(top: 12),
                            decoration: BoxDecoration(
                              border: Border(top: BorderSide(color: palette.hairline)),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  LucideIcons.lock,
                                  size: 13,
                                  color: palette.isDark ? EchoColors.jade : EchoColors.jadeDeep,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    l10n.sidebarPrivacyNote,
                                    style: Theme.of(context).textTheme.labelSmall
                                        ?.copyWith(color: scheme.onSurfaceVariant, height: 1.5),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                VerticalDivider(width: 1, color: palette.hairline),
                Expanded(child: shell),
              ],
            ),
          );
        }

        return Scaffold(
          body: shell,
          bottomNavigationBar: NavigationBar(
            selectedIndex: currentIndex,
            onDestinationSelected: goBranch,
            destinations: [
              for (var i = 0; i < destinations.length; i++)
                NavigationDestination(icon: navIcon(i), label: destinations[i].label),
            ],
          ),
        );
      },
    );
  }
}

/// 侧栏的一行导航项（原型 `.side-nav button`）：15px 图标 + 文字同行、
/// 左对齐，选中态浅底圆角胶囊 + 琥珀图标，右侧小号琥珀数字角标。
final class _SideNavItem extends StatelessWidget {
  const _SideNavItem({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.badgeCount,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final int? badgeCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.echo;
    final showBadge = badgeCount != null && badgeCount! > 0;
    // 选中 = 浅底圆角胶囊（原型 .on 的 raised 底），图标换 accent。
    final background = selected ? palette.surface : Colors.transparent;
    final fg = selected ? scheme.onSurface : scheme.onSurfaceVariant;
    final iconColor = selected ? palette.accentOnSurface : fg;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: Material(
          color: background,
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onTap,
            child: ConstrainedBox(
              // 触达面积 ≥ 44（a11y：行式导航的自绘项也要有足够 tap target）。
              constraints: const BoxConstraints(minHeight: 44),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                child: Row(
                  children: [
                    Icon(icon, size: 16, color: iconColor),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontSize: 13,
                          color: fg,
                          fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
                        ),
                      ),
                    ),
                    // accent 数字角标（原型 .nbadge）：小号 accent 文字 + 淡 accent 底胶囊。
                    if (showBadge)
                      Container(
                        key: const ValueKey('side-nav-badge'),
                        padding: const EdgeInsets.symmetric(horizontal: 7),
                        constraints: const BoxConstraints(minHeight: 17),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: palette.accent.withValues(alpha: 0.13),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '$badgeCount',
                          style: TextStyle(
                            fontSize: 10.5,
                            height: 1.2,
                            color: palette.accentOnSurface,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
