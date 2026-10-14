/// 平台适配层：宽屏（≥ 840）用侧边栏 NavigationRail，窄屏用底部 NavigationBar。
/// 桌面宽屏下侧栏带头部品牌区与分组标签，是常驻主导航而不是手机的旋转。
/// 「归置」与「总结」标签带琥珀数字徽标（待确认数 / 当天无总结时的已确认段数）。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../l10n/app_localizations.dart';
import '../providers/providers.dart';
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
    // 徽标计数：归置 tab=待确认数；总结 tab=已确认段数（仅当天还没有总结时）。
    final pendingCount = ref.watch(pendingCountProvider).value ?? 0;
    final confirmedCount = ref.watch(confirmedCountProvider).value ?? 0;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final hasTodaySummary = (ref.watch(summaryOfDayProvider(today)).value?.markdown ?? '').isNotEmpty;
    final badgeCounts = <int?>[
      pendingCount,
      null,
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

    // 目标图标：计数 > 0 时包一层琥珀数字徽标（tabular figures）。
    Widget navIcon(int index) {
      final icon = Icon(destinations[index].icon, semanticLabel: destinations[index].label);
      final count = badgeCounts[index];
      if (count == null || count <= 0) {
        return icon;
      }
      return Badge(
        backgroundColor: EchoColors.recording,
        label: Text(
          '$count',
          style: TextStyle(
            color: Colors.black87,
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

        if (useRail) {
          final scheme = Theme.of(context).colorScheme;
          final dark = Theme.of(context).brightness == Brightness.dark;
          return Scaffold(
            body: Row(
              children: [
                SafeArea(
                  child: Container(
                    width: 216,
                    // 中性底色：亮色暖纸（靠描边分层），暗色比夜底略浅半档，
                    // 不用 surfaceContainerLow 的 Material you 紫灰 tint。
                    color: dark ? EchoColors.sidebarDark : EchoColors.sidebarLight,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 20),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                          child: Row(
                            children: [
                              Icon(LucideIcons.audioWaveform, size: 22, color: scheme.primary),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  Localizations.localeOf(context).languageCode == 'en'
                                      ? AppIdentity.nameEn
                                      : AppIdentity.nameZh,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: NavigationRail(
                            selectedIndex: currentIndex,
                            onDestinationSelected: goBranch,
                            labelType: NavigationRailLabelType.all,
                            useIndicator: true,
                            backgroundColor: Colors.transparent,
                            destinations: [
                              for (var i = 0; i < destinations.length; i++)
                                NavigationRailDestination(
                                  icon: navIcon(i),
                                  selectedIcon: navIcon(i),
                                  label: Text(destinations[i].label),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const VerticalDivider(width: 1),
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
