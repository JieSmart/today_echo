/// 样张 §7 自绘保留件区（换 token 后的形态基准，showcase-spec §7）。
///
/// 7.1 日历面板（缩小版）：样张内自绘 Grid，选中日=recordingDeep 实心 +
/// recordingOn 白字、今日=亮色 recordingInk/暗色 recording 描边、
/// 有录音日=青瓷点标；星期缩写/月年走 intl——日期符号数据由本区
/// 入口显式 [initializeDateFormatting] 加载（无 Material 本地化依赖，
/// 中英各验一次，M11；环 5 日历迁移沿用同一口径）。7.2 实时波形（静帧
/// 样本）：48 柱，活跃柱=蓝、静默柱=onSurfaceVariant 淡化（几何常量
/// 对齐 live_waveform.dart）。7.3 说话人时间轴（样本）：复用现有
/// SpeakerTimeline（speakerPalette 五色不变）。7.4 步进器：样张内自绘
/// token 版（描边=outline、启用=onSurface、禁用=onSurfaceVariant），
/// 是环 11 迁移 settings 页 EchoStepper 时沿用的口径（旧实现不动）。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../theme/theme.dart';
import '../../widgets/speaker_timeline.dart';
import '../showcase_state.dart';

/// §7 自绘保留件区。
Widget selfDrawnSection(BuildContext context, ShowcaseState state, VoidCallback refresh) {
  return prism.generateSection(
    title: '7 · 自绘保留件区',
    items: [
      // 7.1 日历面板（缩小版）：选中日 recordingDeep 实心 + 白字、今日
      // 亮色 recordingInk/暗色 recording 描边、有录音日青瓷点标；星期/
      // 月年走 intl（M11 中英各验一次）。
      const _SampleCalendar(),
      // 7.2 实时波形（静帧样本）：48 柱，蓝语义只在录制相关出现。
      const _SampleWaveform(),
      // 7.3 说话人时间轴（样本）：复用现有自绘实现（五色低饱和不抢状态色）。
      SpeakerTimeline(
        utterances: const [
          Utterance(
            start: Duration(seconds: 8),
            end: Duration(seconds: 96),
            speaker: 1,
            text: '周会讨论',
          ),
          Utterance(
            start: Duration(seconds: 104),
            end: Duration(seconds: 248),
            speaker: 2,
            text: '散步时的想法',
          ),
          Utterance(
            start: Duration(seconds: 262),
            end: Duration(seconds: 430),
            speaker: 1,
            text: '睡前复盘',
          ),
          Utterance(
            start: Duration(seconds: 445),
            end: Duration(seconds: 610),
            speaker: 3,
            text: '深夜灵感',
          ),
          Utterance(
            start: Duration(seconds: 622),
            end: Duration(seconds: 700),
            speaker: null,
            text: '无人声片段',
          ),
        ],
        total: const Duration(minutes: 12),
      ),
      const SizedBox(height: 6),
      // 7.4 步进器：加减可用、边界禁用态正确。样张内自绘 token 版
      // （描边=outline、启用=onSurface、禁用=onSurfaceVariant，
      // showcase-spec §7.4）；settings_widgets.dart 的旧 EchoStepper
      // 是环 11 迁移的事，不动。
      prism.ListRow(
        title: const Text('录音保留天数'),
        trailing: _SampleStepper(
          key: const Key('showcase-stepper'),
          value: state.retentionDays,
          step: 1,
          min: 1,
          max: 10,
          format: (v) => '$v 天',
          onChanged: (v) {
            state.retentionDays = v;
            refresh();
          },
          minusKey: const Key('showcase-stepper-minus'),
          plusKey: const Key('showcase-stepper-plus'),
        ),
      ),
    ],
    footer:
        '日历选中=recordingDeep 实心+白字、今日=蓝描边（亮色 Ink 档/暗色本色）、'
        '有录音日=青瓷点标，'
        '星期/月名中文（中英各验一次）；波形蓝语义只在录制相关出现、'
        '柱高不等不溢出；时间轴五色低饱和、textScaler 2.0 不重叠；'
        '步进器边界禁用态正确、焦点环可见',
  );
}

/// 7.1 样张内自绘月历（缩小版）。
///
/// 只展示当前月的静态网格：选中日 = 样本「今天」往前两天的所在日
/// （recordingDeep 实心 + recordingOn 白字）、样本今天 = 亮色
/// recordingInk / 暗色 recording 描边环、本月
/// 「有录音」的日子 = 青瓷点标（EchoColors.jade / jadeDeep 显式语义色）。
/// 星期缩写与月年标题走 intl DateFormat——日期符号数据由本入口显式
/// [initializeDateFormatting] 按当前 locale 加载（M11：无
/// Material 本地化兜底；环 5 日历迁移沿用同一口径，中英各验
/// 一次）。样本日期固定化（P3-8）：样本「今天」收进当月安全区间
/// [15, 28]，保证 selected/recorded 永远落本月，样张形态不随真实日期
/// 漂移；所有样本日归一为零点（与 calendar_panel 的 _sameDay /
/// todayStart 同口径）后比较，三态真实渲染。
final class _SampleCalendar extends StatefulWidget {
  const _SampleCalendar();

  @override
  State<_SampleCalendar> createState() => _SampleCalendarState();
}

final class _SampleCalendarState extends State<_SampleCalendar> {
  /// 每天格子的边长。
  static const _cell = 34.0;

  /// 已触发过初始化请求的 locale（幂等：同 locale 重复构建不重复加载）。
  static final _initializing = <String>{};

  /// 日期符号数据已就绪的 locale（就绪前先不画网格，避免 DateFormat
  /// 抛 LocaleDataException）。
  static final _ready = <String>{};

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

  @override
  Widget build(BuildContext context) {
    if (!_ready.contains(Localizations.localeOf(context).toString())) {
      // 首帧占位（数据加载在下一帧完成，不产生可见闪烁）。
      return const SizedBox.shrink();
    }
    final scheme = prism.ColorScheme.of(context);
    final dark = prism.Theme.brightnessOf(context) == Brightness.dark;
    final locale = Localizations.localeOf(context);
    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month, 1);
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;

    // 样本数据固定化（P3-8）：把真实今天收进当月安全区间 [15, 28]，
    // 往前减 1/2/6/12 天都还在本月（每月任意一天打开样张，三态形态
    // 稳定不漂移）；全部归一到零点日再比较（calendar_panel._sameDay
    // 口径），「今日环」「选中实心」「青瓷点」真实可渲染。
    final safeDay = now.day.clamp(15, 28).toInt();
    final today = DateTime(now.year, now.month, safeDay);
    final selected = DateTime(now.year, now.month, safeDay - 2);
    final recorded = <DateTime>{
      DateTime(now.year, now.month, safeDay - 1),
      DateTime(now.year, now.month, safeDay - 6),
      DateTime(now.year, now.month, safeDay - 12),
    };

    // 星期标题行：intl 'E'（zh=周一…周日 / en=Mon…），列序从周一开始
    // （Dart weekday 1=周一，与 AppLocalizations 中英一致）；格子里
    // FittedBox 防 textScaler 2.0 溢出。
    final weekdayLabels = <String>[];
    for (var day = 1; day <= 7; day++) {
      weekdayLabels.add(DateFormat.E(locale.toString()).format(DateTime(now.year, now.month, day)));
    }
    final leadingBlanks = monthStart.weekday - 1;
    // 第 i 列（0 起）对应 weekday = i+1；取当月 day 1..7 里该星期几的标签
    // （weekdayLabels 下标 = day - 1）。
    String weekdayLabel(int column) => weekdayLabels[(column - leadingBlanks + 14) % 7];

    Widget dayCell(int day) {
      final dayDate = DateTime(today.year, today.month, day);
      // 全部是零点日：== 即 _sameDay（calendar_panel:85-86 口径）。
      final isSelected = dayDate == selected;
      final isToday = dayDate == today;
      final hasRecords = recorded.contains(dayDate);
      final isFuture = dayDate.isAfter(today);

      // null = 无填充（非选中/非今日时只画数字）。
      // 与 calendar_panel 同口径（§2.4#6 / P2b）：选中 = recordingDeep 实心
      // + 白字（5.0:1）；今日 = 亮色 recordingInk / 暗色 recording。
      final accent = dark ? EchoColors.recording : EchoColors.recordingInk;
      final Color? circleColor;
      final Color numberColor;
      if (isSelected) {
        circleColor = EchoColors.recordingDeep;
        numberColor = EchoColors.recordingOn;
      } else if (isToday) {
        circleColor = null;
        numberColor = accent;
      } else {
        circleColor = null;
        numberColor = isFuture ? scheme.onSurfaceVariant.withValues(alpha: 0.45) : scheme.onSurface;
      }

      return SizedBox(
        width: double.infinity,
        height: _cell + 8,
        child: Column(
          children: [
            Container(
              width: _cell,
              height: _cell,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: circleColor,
                border: isToday ? Border.all(color: accent, width: 1.5) : null,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '$day',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.1,
                    fontWeight: isSelected || isToday ? FontWeight.w600 : FontWeight.w400,
                    color: numberColor,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
            // 固定 4px 点区：有录音显示 3px 青瓷点，没有留空（数字不跳动）。
            SizedBox(
              height: 4,
              child: hasRecords && !isSelected
                  ? Container(
                      width: 3,
                      height: 3,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: dark ? EchoColors.jade : EchoColors.jadeDeep,
                      ),
                    )
                  : null,
            ),
          ],
        ),
      );
    }

    final cells = <int?>[
      ...List.filled(leadingBlanks, null),
      for (var day = 1; day <= daysInMonth; day++) day,
    ];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }

    return Column(
      key: const Key('showcase-calendar'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 月年标题（intl yMMMM：zh「2026年11月」/ en「November 2026」）。
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            DateFormat.yMMMM(locale.toString()).format(monthStart),
            style: TextStyle(
              fontFamily: EchoFonts.serif,
              fontFamilyFallback: EchoFonts.serifFallback,
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: scheme.onSurface,
            ),
          ),
        ),
        // 星期标题行。
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        weekdayLabel(i),
                        style: prism.AppTextStyle.caption1
                            .of(context)
                            .copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        // 日期网格（周一起始，7 列）。
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Column(
            children: [
              for (var row = 0; row < cells.length ~/ 7; row++)
                Row(
                  children: [
                    for (var col = 0; col < 7; col++)
                      Expanded(
                        child: cells[row * 7 + col] == null
                            ? const SizedBox(height: _cell + 8)
                            : dayCell(cells[row * 7 + col]!),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 7.2 实时波形静帧样本：48 柱，几何常量对齐 live_waveform.dart
/// （barWidth 3 / barGap 2 / floor 0.04 / ceiling 0.92）。
///
/// 活跃柱 = 蓝（亮色用 recordingInk 档保对比度、暗色用本色；UI.md
/// §3.1），静默柱 = onSurfaceVariant 淡化档。样本电平是固定数组（静帧），
/// 实时版本见 widgets/live_waveform.dart。
final class _SampleWaveform extends StatelessWidget {
  const _SampleWaveform();

  static const _barCount = 48;
  static const _barWidth = 3.0;
  static const _barGap = 2.0;
  static const _floor = 0.04;
  static const _ceiling = 0.92;

  /// 固定样本电平（0–1），两段「人声」簇 + 静默段。
  static const _levels = <double>[
    0.02,
    0.05,
    0.12,
    0.28,
    0.45,
    0.6,
    0.72,
    0.64,
    0.5,
    0.33,
    0.18,
    0.08,
    0.03,
    0.02,
    0.04,
    0.06,
    0.1,
    0.16,
    0.24,
    0.38,
    0.55,
    0.7,
    0.82,
    0.75,
    0.58,
    0.4,
    0.26,
    0.15,
    0.07,
    0.03,
    0.02,
    0.03,
    0.05,
    0.08,
    0.14,
    0.2,
    0.3,
    0.44,
    0.62,
    0.78,
    0.68,
    0.52,
    0.36,
    0.22,
    0.12,
    0.06,
    0.03,
    0.02,
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = prism.ColorScheme.of(context);
    final dark = prism.Theme.brightnessOf(context) == Brightness.dark;
    final active = dark ? EchoColors.recording : EchoColors.recordingInk;
    final silent = scheme.onSurfaceVariant.withValues(alpha: 0.35);
    return CustomPaint(
      key: const Key('showcase-waveform'),
      size: const Size(double.infinity, 56),
      painter: _WaveformPainter(active: active, silent: silent),
    );
  }
}

/// 静帧波形绘制（与 live_waveform.dart 的 _WaveformPainter 同一几何）。
final class _WaveformPainter extends CustomPainter {
  const _WaveformPainter({required this.active, required this.silent});

  final Color active;
  final Color silent;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    final radius = Radius.circular(_SampleWaveform._barWidth / 2);
    for (var i = 0; i < _SampleWaveform._barCount; i++) {
      final x = i * (_SampleWaveform._barWidth + _SampleWaveform._barGap);
      final level = _SampleWaveform._levels[i];
      final normalized =
          _SampleWaveform._floor + (_SampleWaveform._ceiling - _SampleWaveform._floor) * level;
      final barHeight = size.height * normalized;
      paint.color = level >= 0.1 ? active : silent;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, (size.height - barHeight) / 2, _SampleWaveform._barWidth, barHeight),
          radius,
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_WaveformPainter oldDelegate) =>
      oldDelegate.active != active || oldDelegate.silent != silent;
}

/// 7.4 样张内自绘 token 版步进器（换 Prism token 后的形态基准）。
///
/// 描边 = scheme.outline、启用 = onSurface、禁用 = onSurfaceVariant
/// （showcase-spec §7.4 / UI.md §4.9「EchoStepper 描边/禁用态走
/// outline/onSurfaceVariant」；P2 复检补上启用/禁用两态色差——禁用比
/// 启用弱一档，用户到边界能看出不可点）。
/// 这是环 11 迁移 settings 页 EchoStepper 时沿用的 token 口径——
/// settings_widgets.dart 的旧实现（走 EchoPalette + Material
/// Theme.of(context)，环 13 删桥后即崩）不在这里动，避免跨环改动。
/// 加减与边界行为与旧 EchoStepper 完全一致（变化量 clamp 到边界）。
final class _SampleStepper extends StatelessWidget {
  const _SampleStepper({
    super.key,
    required this.value,
    required this.step,
    required this.min,
    required this.max,
    required this.format,
    required this.onChanged,
    this.minusKey,
    this.plusKey,
  });

  final int value;
  final int step;
  final int min;
  final int max;
  final String Function(int value) format;
  final ValueChanged<int> onChanged;
  final Key? minusKey;
  final Key? plusKey;

  @override
  Widget build(BuildContext context) {
    final scheme = prism.ColorScheme.of(context);
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: scheme.outline),
        borderRadius: prism.AppRadius.sm, // 8px，与旧 EchoStepper 一致。
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _stepButton(
            context,
            key: minusKey,
            icon: LucideIcons.minus,
            // 允许「当前值 + 步长」不整除边界：只要不在下限之下就可用，
            // 变化量 clamp 到边界（与旧 EchoStepper 行为一致）。
            enabled: value > min,
            onPressed: () => onChanged((value - step).clamp(min, max)),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 74),
            child: Text(
              format(value),
              textAlign: TextAlign.center,
              style: prism.AppTextStyle.caption1
                  .of(context)
                  .copyWith(
                    fontFamily: EchoFonts.mono,
                    fontFamilyFallback: EchoFonts.monoFallback,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
            ),
          ),
          _stepButton(
            context,
            key: plusKey,
            icon: LucideIcons.plus,
            enabled: value < max,
            onPressed: () => onChanged((value + step).clamp(min, max)),
          ),
        ],
      ),
    );
  }

  Widget _stepButton(
    BuildContext context, {
    Key? key,
    required IconData icon,
    required bool enabled,
    required VoidCallback onPressed,
  }) {
    final scheme = prism.ColorScheme.of(context);
    return prism.IconButton(
      key: key,
      onPressed: enabled ? onPressed : null,
      icon: Icon(icon),
      style: prism.ButtonStyle.from(
        // 启用=onSurface（强一档、可点）、禁用=onSurfaceVariant（弱一档、
        // 不可点）：两态色值不同，用户到边界能看出已禁用（P2 复检）。
        foregroundColor: scheme.onSurface,
        disabledForegroundColor: scheme.onSurfaceVariant,
        iconSize: 14,
        padding: EdgeInsets.zero,
        // 触控区 44×44 ≥ kMinInteractiveDimension（UI.md §6；原 32×32
        // 是旧 EchoStepper 遗留，样张作为环 11 迁移基准不再往下带）。
        minimumSize: const Size(44, 44),
        maximumSize: const Size(44, 44),
      ),
    );
  }
}
