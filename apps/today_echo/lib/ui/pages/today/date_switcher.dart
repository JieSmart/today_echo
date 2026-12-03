/// 日期切换条：前一天 / 后一天按钮（总结页用；「今天」页的日期
/// 点击日历入口见 today_page 的 _TodayHead）。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../../l10n/app_localizations.dart';
import '../../providers/providers.dart';
import '../../widgets/format.dart';

/// 日期切换条。
final class DateSwitcher extends ConsumerWidget {
  const DateSwitcher({required this.day, super.key});

  final DateTime day;

  DateTime get _startOfDay => DateTime(day.year, day.month, day.day);

  Future<void> _shift(WidgetRef ref, int days) async {
    final next = ref.read(selectedDayProvider).add(Duration(days: days));
    EchoLog.info('界面', '总结页切换日期：${formatDayLabel(next)}');
    ref.read(selectedDayProvider.notifier).shift(days);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return Row(
      children: [
        prism.IconButton(
          tooltip: l10n.prevDay,
          onPressed: () => _shift(ref, -1),
          icon: const Icon(LucideIcons.chevronLeft, size: 18, semanticLabel: 'prev'),
        ),
        Expanded(
          child: Center(
            child: Text(
              // 跟随界面语言（而非机器 locale），避免中文界面里混出英文日期。
              formatDate(_startOfDay, locale: Localizations.maybeLocaleOf(context)?.toString()),
              style: prism.AppTextStyle.title3
                  .of(context)
                  .copyWith(
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
            ),
          ),
        ),
        prism.IconButton(
          tooltip: l10n.nextDay,
          onPressed: () => _shift(ref, 1),
          icon: const Icon(LucideIcons.chevronRight, size: 18, semanticLabel: 'next'),
        ),
      ],
    );
  }
}
