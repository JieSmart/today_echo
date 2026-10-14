/// 日期切换条：前一天 / 后一天按钮 + 日历选择。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers/providers.dart';
import '../../widgets/format.dart';

/// 日期切换条。
final class DateSwitcher extends ConsumerWidget {
  const DateSwitcher({required this.day, super.key});

  final DateTime day;

  DateTime get _startOfDay => DateTime(day.year, day.month, day.day);

  Future<void> _shift(WidgetRef ref, int days) async {
    ref.read(selectedDayProvider.notifier).shift(days);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return Row(
      children: [
        IconButton(
          tooltip: l10n.prevDay,
          onPressed: () => _shift(ref, -1),
          icon: const Icon(LucideIcons.chevronLeft, semanticLabel: 'prev'),
        ),
        Expanded(
          child: Center(
            child: Text(
              // 跟随界面语言（而非机器 locale），避免中文界面里混出英文日期。
              formatDate(
                _startOfDay,
                locale: Localizations.maybeLocaleOf(context)?.toString(),
              ),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: l10n.nextDay,
          onPressed: () => _shift(ref, 1),
          icon: const Icon(LucideIcons.chevronRight, semanticLabel: 'next'),
        ),
      ],
    );
  }
}
