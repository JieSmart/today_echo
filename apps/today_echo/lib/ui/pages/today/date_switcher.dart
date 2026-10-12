/// 日期切换条：前一天 / 后一天按钮 + 日历选择。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers/providers.dart';
import '../../widgets/format.dart';

/// 日期切换条。
final class DateSwitcher extends ConsumerWidget {
  const DateSwitcher({required this.day, super.key});

  final DateTime day;

  DateTime get _startOfDay => DateTime(day.year, day.month, day.day);

  Future<void> _shift(BuildContext context, WidgetRef ref, int days) async {
    ref.read(selectedDayProvider.notifier).shift(days);
  }

  Future<void> _pickDate(BuildContext context, WidgetRef ref) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startOfDay,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) {
      ref.read(selectedDayProvider.notifier).set(DateTime(picked.year, picked.month, picked.day));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return Row(
      children: [
        IconButton(
          tooltip: l10n.prevDay,
          onPressed: () => _shift(context, ref, -1),
          icon: const Icon(LucideIcons.chevronLeft, semanticLabel: 'prev'),
        ),
        Expanded(
          child: Center(
            child: TextButton.icon(
              onPressed: () => _pickDate(context, ref),
              icon: const Icon(LucideIcons.calendarDays, size: 18),
              label: Text(formatDate(_startOfDay, locale: Intl.getCurrentLocale())),
            ),
          ),
        ),
        IconButton(
          tooltip: l10n.nextDay,
          onPressed: () => _shift(context, ref, 1),
          icon: const Icon(LucideIcons.chevronRight, semanticLabel: 'next'),
        ),
      ],
    );
  }
}
