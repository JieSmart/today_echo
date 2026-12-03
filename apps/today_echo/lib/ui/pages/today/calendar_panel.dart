/// 「选择日期」日历面板：点「今天」页头衬线日期后弹出的月历。
///
/// 保留自绘月历 Grid（Flutter 没有内置月历；Prism 亦无日历组件，UI.md
/// §4.9）。环 5 起：弹层换 `prism.showFormSheet`（宽屏居中表单卡 / 移动端
/// 底部 sheet，UI.md §4.6）；用色换 Prism token——选中 = recordingDeep
/// 实心 + 白字、今天 = 蓝细环 + 淡底（亮色走 recordingInk 档，§2.4#6）、
/// 有录音的日子在数字下方打 3px 点、未来日期置灰禁用；星期缩写与月年
/// 标题走 intl DateFormat（`initializeDateFormatting` 显式加载，中英各验，
/// M11 提前闭环）。数字统一 tabular figures。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../../l10n/app_localizations.dart';
import '../../providers/providers.dart';
import '../../theme/theme.dart';

/// 弹出日历；选中某天后 pop 回该日期（取消 / 点外部返回 null），
/// 由调用方决定跳转（today_page 写回 selectedDayProvider）。
Future<DateTime?> showEchoCalendarDialog(BuildContext context, {required DateTime selectedDay}) {
  return prism.showFormSheet<DateTime>(
    context: context,
    builder: (sheetContext) => EchoCalendarPanel(selectedDay: selectedDay),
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
  /// 已触发过 intl 初始化请求的 locale（幂等：同 locale 重复构建不重复加载）。
  static final _initializing = <String>{};

  /// 日期符号数据已就绪的 locale（就绪前先不画网格，避免 DateFormat
  /// 抛 LocaleDataException；首帧占位，数据加载在下一帧完成）。
  static final _ready = <String>{};

  /// 正在浏览的月份（取该月 1 号；翻月只改这个，不写回 selectedDay）。
  late DateTime _month = DateTime(widget.selectedDay.year, widget.selectedDay.month);

  @override
  void initState() {
    super.initState();
    EchoLog.debug('页面', '打开日期选择面板（选中 ${widget.selectedDay.month}月${widget.selectedDay.day}日）');
  }

  @override
  void dispose() {
    EchoLog.debug('页面', '关闭日期选择面板');
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locale = Localizations.localeOf(context).toString();
    if (!_ready.contains(locale) && _initializing.add(locale)) {
      // intl 的 date_symbol_data_local.dart 内置全 locale 数据，加载是
      // 同步的，Future 只跨一个微任务；完成后重建网格。
      initializeDateFormatting(locale).then((_) {
        _ready.add(locale);
        if (mounted) {
          setState(() {});
        }
      });
    }
  }

  void _shiftMonth(int months) {
    final next = DateTime(_month.year, _month.month + months);
    EchoLog.debug('界面', '日历翻月：${next.year}年${next.month}月');
    setState(() => _month = next);
  }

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
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    final locale = Localizations.localeOf(context);
    if (!_ready.contains(locale.toString())) {
      // intl 符号数据就绪前的首帧占位（不产生可见闪烁）。
      return const SizedBox.shrink();
    }

    final monthKey = _month.year * 100 + _month.month;
    final recordedDays = ref.watch(recordedDaysProvider(monthKey)).value ?? const <DateTime>{};

    final firstDay = DateTime(_month.year, _month.month, 1);
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    // 星期标题行：intl 'E'（zh=周一…周日 / en=Mon…），列序从周一开始
    // （Dart weekday 1=周一）；1 号前面补空格对齐。
    final weekdayLabels = <String>[];
    for (var day = 1; day <= 7; day++) {
      weekdayLabels.add(
        DateFormat.E(locale.toString()).format(DateTime(_month.year, _month.month, day)),
      );
    }
    final leadingBlanks = firstDay.weekday - 1;
    // 第 i 列（0 起）对应 weekday = i+1；取当月 day 1..7 里该星期几的标签。
    String weekdayLabel(int column) => weekdayLabels[(column - leadingBlanks + 14) % 7];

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
              prism.IconButton(
                tooltip: l10n.prevMonth,
                onPressed: () => _shiftMonth(-1),
                icon: const Icon(
                  LucideIcons.chevronLeft,
                  size: 18,
                  semanticLabel: 'previous month',
                ),
              ),
              Expanded(
                child: Text(
                  // DateFormat.yMMMM 随 locale 出「2026年10月」/「October 2026」。
                  DateFormat.yMMMM(locale.toString()).format(firstDay),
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
              prism.IconButton(
                tooltip: l10n.nextMonth,
                onPressed: () => _shiftMonth(1),
                icon: const Icon(LucideIcons.chevronRight, size: 18, semanticLabel: 'next month'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          // 星期标题行（intl 'E' 随 locale：中「周一…」/ en Mon…）。
          SizedBox(
            height: 24,
            child: Row(
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          weekdayLabel(i),
                          style: prism.AppTextStyle.caption2
                              .of(context)
                              .copyWith(
                                color: scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w500,
                              ),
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
/// - 选中（当前查看日）= recordingDeep 实心圆底 + 白字（5.0:1，P2b）；
/// - 今天 = primary/Ink 细环 + 淡底（Tooltip「今天」保证可达性）；
/// - 有片段 = 数字下方 3px 点（选中日不显示点，选中样式本身已表达；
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
    final scheme = prism.ColorScheme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final dark = prism.Theme.brightnessOf(context) == Brightness.dark;
    // 选中/今日走蓝族（UI.md §2.4#6 / §3.1）：亮色今日数字/描边显式走
    // recordingInk 档（对暖纸底 5.8:1 ≥4.5:1 AA，scheme.primary 即种子
    // 本色 3.18:1 不达标）；暗色用 recording 本色。选中实心底用
    // recordingDeep（白字 5.0:1，P2b），不取 scheme.primary 实心底
    //（白字 onPrimary 仅 3.68:1）。「有录音日」打点 = 青瓷显式语义色
    // （UI.md §2.2a / §4.9：确认日 = success 语义走 jade 族，不是
    // successContainer 库绿）。不散落 hex。
    final accent = dark ? EchoColors.recording : EchoColors.recordingInk;
    final selectedFill = EchoColors.recordingDeep;
    final dotColor = dark ? EchoColors.jade : EchoColors.jadeDeep;

    // 选中优先于「未来禁用」：选中态是用户刚点的查看日，永远可再点。
    final disabled = isFuture && !isSelected;
    final showDot = hasRecords && !isSelected;

    final cell = prism.PressSurface(
      key: Key(
        'calendar-day-${day.year}-${day.month.toString().padLeft(2, '0')}-'
        '${day.day.toString().padLeft(2, '0')}',
      ),
      // 选中 = recordingDeep 实心；今天 = primary/Ink 淡底 + 细环；其余透明
      //（字面透明：本文件不 import material，Colors 不在 widgets 导出）。
      fill: isSelected
          ? selectedFill
          : isToday
          ? accent.withValues(alpha: 0.08)
          : const Color(0x00000000),
      shape: prism.AppShape.circle,
      side: isToday ? BorderSide(color: accent, width: 1.5) : BorderSide.none,
      look: prism.PressLook.tint,
      onPressed: disabled
          ? null
          : () {
              EchoLog.info('界面', '日历选择日期：${day.year}年${day.month}月${day.day}日');
              Navigator.of(context).pop(day);
            },
      child: SizedBox(
        width: 36,
        height: 36,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${day.day}',
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.15,
                    fontWeight: isSelected || isToday ? FontWeight.w600 : FontWeight.w400,
                    color: isSelected
                        ? EchoColors.recordingOn
                        : isToday
                        ? accent
                        : isFuture
                        ? scheme.onSurfaceVariant.withValues(alpha: 0.45)
                        : scheme.onSurface,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(height: 1),
              // 固定 4px 高的点区：有数据显示 3px 点，没有则留空，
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
                        decoration: BoxDecoration(shape: BoxShape.circle, color: dotColor),
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
    if (isToday) {
      // 今天格子：tooltip 提示「今天」（l10n.tabToday，可达性）。
      return SizedBox(
        width: double.infinity,
        height: 40,
        child: prism.Tooltip(message: l10n.tabToday, child: cell),
      );
    }
    return SizedBox(width: double.infinity, height: 40, child: cell);
  }
}
