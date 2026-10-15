/// 「选择日期」日历面板：点「今天」页头衬线日期后弹出的月历对话框。
///
/// 自绘月历 Grid（Flutter 没有内置月历，也不引入 Material 日期选择器的
/// 默认气质）：「灯下誊写」语言——surface 底 + 1px outlineVariant 描边
/// （radius 16 细描边块）+ 无投影（DESIGN.md §4.1 / §6.3，Dialog 关掉
/// elevation、描边用 Container 自绘）。用色按 §2.8：琥珀 = 选中 / 主动，
/// 有片段的日子在数字下方打 3px 琥珀点，未来日期置灰禁用（还没发生）。
/// 「今天」用琥珀细环强调；星期标题行与月标题直接取
/// MaterialLocalizations（narrowWeekdays / formatMonthYear），中英文
/// 都随 locale 正确。数字统一 tabular figures（§3.4）。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers/providers.dart';
import '../../theme/theme.dart';

/// 弹出日历对话框；选中某天后 pop 回该日期（取消 / 点外部返回 null），
/// 由调用方决定跳转（today_page 写回 selectedDayProvider）。
Future<DateTime?> showEchoCalendarDialog(
  BuildContext context, {
  required DateTime selectedDay,
}) {
  final scheme = Theme.of(context).colorScheme;
  return showDialog<DateTime>(
    context: context,
    builder: (dialogContext) => Dialog(
      backgroundColor: scheme.surface,
      // DESIGN.md §6.3：不用 Material 投影层级，容器层级靠 1px 描边表达。
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      // 7 列日历格（7 × 44）+ 左右 16 内边距 → 面板定宽，月标题与网格对齐。
      child: SizedBox(
        width: 340,
        child: Container(
          // Dialog 没有边框参数，细描边块在这里自绘。
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: EchoCalendarPanel(selectedDay: selectedDay),
        ),
      ),
    ),
  );
}

/// 月历面板本体：翻月 + 星期标题 + 日期网格（打点 / 今天环 / 选中态）。
final class EchoCalendarPanel extends ConsumerStatefulWidget {
  const EchoCalendarPanel({super.key, required this.selectedDay});

  /// 当前查看的那天（日历打开时的选中态，不随翻月变化）。
  final DateTime selectedDay;

  @override
  ConsumerState<EchoCalendarPanel> createState() => _EchoCalendarPanelState();
}

final class _EchoCalendarPanelState extends ConsumerState<EchoCalendarPanel> {
  /// 正在浏览的月份（取该月 1 号；翻月只改这个，不写回 selectedDay）。
  late DateTime _month = DateTime(
    widget.selectedDay.year,
    widget.selectedDay.month,
  );

  void _shiftMonth(int months) =>
      setState(() => _month = DateTime(_month.year, _month.month + months));

  /// 网格里的一格：null 是对齐用的空格，否则构造当月该天的日期格。
  Widget _buildCell(
    int? dayNumber, {
    required Set<DateTime> recordedDays,
    required DateTime todayStart,
  }) {
    if (dayNumber == null) {
      return const SizedBox(height: 40);
    }
    final day = DateTime(_month.year, _month.month, dayNumber);
    return _DayCell(
      day: day,
      isSelected: _sameDay(widget.selectedDay, day),
      isToday: _sameDay(todayStart, day),
      hasRecords: recordedDays.contains(day),
      isFuture: day.isAfter(todayStart),
    );
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final monthKey = _month.year * 100 + _month.month;
    final recordedDays =
        ref.watch(recordedDaysProvider(monthKey)).value ?? const <DateTime>{};

    final firstDay = DateTime(_month.year, _month.month, 1);
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    // narrowWeekdays 以周日为下标 0；按 locale 的首日（firstDayOfWeekIndex）
    // 重排星期标题行，再算 1 号前面要补几个空格。
    final narrowWeekdays = localizations.narrowWeekdays;
    final start = localizations.firstDayOfWeekIndex;
    final leadingBlanks =
        (firstDay.weekday % 7 - start + 7) % 7;
    final cells = <int?>[
      ...List.filled(leadingBlanks, null),
      for (var day = 1; day <= daysInMonth; day++) day,
    ];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }

    final today = DateTime.now();
    final todayStart = DateTime(today.year, today.month, today.day);

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 月标题行：衬线「2026年10月」（与页头日期同一衬线语言）+ 翻月箭头。
          Row(
            children: [
              IconButton(
                tooltip: l10n.prevMonth,
                visualDensity: VisualDensity.compact,
                onPressed: () => _shiftMonth(-1),
                icon: const Icon(
                  LucideIcons.chevronLeft,
                  size: 18,
                  semanticLabel: 'previous month',
                ),
              ),
              Expanded(
                child: Text(
                  // formatMonthYear 随 locale 出「2026年10月」/「October 2026」。
                  localizations.formatMonthYear(firstDay),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: EchoFonts.serif,
                    fontFamilyFallback: EchoFonts.serifFallback,
                    fontSize: 17,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              IconButton(
                tooltip: l10n.nextMonth,
                visualDensity: VisualDensity.compact,
                onPressed: () => _shiftMonth(1),
                icon: const Icon(
                  LucideIcons.chevronRight,
                  size: 18,
                  semanticLabel: 'next month',
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          // 星期标题行（narrowWeekdays 随 locale：中「一二三…」/ en S M T…）。
          SizedBox(
            height: 24,
            child: Row(
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: Center(
                      child: Text(
                        narrowWeekdays[(start + i) % 7],
                        style: textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          // 日期网格：每行固定 7 格（补空对齐），格内是圆形可点区域。
          for (var row = 0; row < cells.length ~/ 7; row++)
            Row(
              children: [
                for (var col = 0; col < 7; col++)
                  Expanded(
                    child: _buildCell(
                      cells[row * 7 + col],
                      recordedDays: recordedDays,
                      todayStart: todayStart,
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// 单个日期格：圆形可点区域 + 状态表达。
///
/// - 选中（当前查看日）= 琥珀实心圆底 + onPrimary 字（§2.8 琥珀 = 选中）；
/// - 今天 = 琥珀细环 + 琥珀字（Tooltip「今天」保证可达性）；
/// - 有片段 = 数字下方 3px 琥珀点（选中日不显示点，选中样式本身已表达；
///   最近删除的片段也算「有数据」，见 recordedDaysProvider 的取舍注释）；
/// - 未来日期 = 置灰禁用（产品逻辑：还没发生）；无数据的日子仍可点
///   （允许跳到空日看时间轴空态）。
final class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.isSelected,
    required this.isToday,
    required this.hasRecords,
    required this.isFuture,
  });

  final DateTime day;
  final bool isSelected;
  final bool isToday;
  final bool hasRecords;
  final bool isFuture;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // 亮色取 scheme.primary（= 琥珀 recordingInk 档，对暖纸底 ≥4.5:1），
    // 暗色即琥珀本色——打点与环都走语义色，不散落 hex（§6.6）。
    final accent = scheme.primary;

    final BoxDecoration circle;
    final Color numberColor;
    if (isSelected) {
      circle = BoxDecoration(shape: BoxShape.circle, color: accent);
      numberColor = scheme.onPrimary;
    } else if (isToday) {
      circle = BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: accent, width: 1.5),
        color: accent.withValues(alpha: 0.08),
      );
      numberColor = accent;
    } else {
      circle = const BoxDecoration();
      numberColor = isFuture
          ? scheme.onSurfaceVariant.withValues(alpha: 0.45)
          : scheme.onSurface;
    }

    // 选中优先于「未来禁用」：选中态是用户刚点的查看日，永远可再点。
    final disabled = isFuture && !isSelected;
    final showDot = hasRecords && !isSelected;

    Widget cell = InkWell(
      key: Key(
        'calendar-day-${day.year}-${day.month.toString().padLeft(2, '0')}-'
        '${day.day.toString().padLeft(2, '0')}',
      ),
      borderRadius: BorderRadius.circular(20),
      onTap: disabled ? null : () => Navigator.of(context).pop(day),
      child: Center(
        child: Container(
          width: 36,
          height: 36,
          decoration: circle,
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${day.day}',
                style: TextStyle(
                  fontSize: 14,
                  height: 1.15,
                  fontWeight:
                      isSelected || isToday ? FontWeight.w600 : FontWeight.w400,
                  color: numberColor,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 1),
              // 固定 4px 高的点区：有数据显示 3px 琥珀点，没有则留空，
              // 数字不因打点出现/消失而上下跳动。
              SizedBox(
                height: 4,
                child: showDot
                    ? Container(
                        key: Key(
                          'calendar-dot-${day.year}-'
                          '${day.month.toString().padLeft(2, '0')}-'
                          '${day.day.toString().padLeft(2, '0')}',
                        ),
                        width: 3,
                        height: 3,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: accent),
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
    if (isToday) {
      cell = Tooltip(message: MaterialLocalizations.of(context).currentDateLabel, child: cell);
    }
    return SizedBox(width: double.infinity, height: 40, child: cell);
  }
}
