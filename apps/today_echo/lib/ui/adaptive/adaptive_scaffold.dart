/// 平台适配层：宽屏（≥ 840）用侧边栏 NavigationRail，窄屏用底部 NavigationBar。
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../l10n/app_localizations.dart';

/// 侧边栏布局的最小宽度。
const wideLayoutBreakpoint = 840.0;

/// 应用主框架：包裹 [StatefulNavigationShell]，按宽度选择侧栏或底栏。
final class AdaptiveScaffold extends StatelessWidget {
  const AdaptiveScaffold({required this.shell, super.key});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final destinations = [
      (icon: LucideIcons.house, label: l10n.tabToday),
      (icon: LucideIcons.fileText, label: l10n.tabSummary),
      (icon: LucideIcons.search, label: l10n.tabSearch),
      (icon: LucideIcons.settings, label: l10n.tabSettings),
    ];
    final currentIndex = shell.currentIndex;

    return LayoutBuilder(
      builder: (context, constraints) {
        final useRail = constraints.maxWidth >= wideLayoutBreakpoint;
        void goBranch(int index) =>
            shell.goBranch(index, initialLocation: index == shell.currentIndex);

        if (useRail) {
          return Scaffold(
            body: Row(
              children: [
                SafeArea(
                  child: NavigationRail(
                    selectedIndex: currentIndex,
                    onDestinationSelected: goBranch,
                    labelType: NavigationRailLabelType.all,
                    destinations: [
                      for (final d in destinations)
                        NavigationRailDestination(
                          icon: Icon(d.icon, semanticLabel: d.label),
                          selectedIcon: Icon(d.icon, semanticLabel: d.label),
                          label: Text(d.label),
                        ),
                    ],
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
              for (final d in destinations)
                NavigationDestination(
                  icon: Icon(d.icon, semanticLabel: d.label),
                  label: d.label,
                ),
            ],
          ),
        );
      },
    );
  }
}
