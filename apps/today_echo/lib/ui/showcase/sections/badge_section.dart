/// 样张 §4 徽章区（M6 自组形态对照，showcase-spec §4）。
///
/// 4.1 元数据标签 MetaChip；4.2 三分类状态徽章 TonalChip ×5（语义色显式
/// 传色，与旧 TriageBadge 语义一致：蓝=需动手、青瓷=已确认、青灰=处理
/// 中、红=删除；明暗两套下文字对比达标）；4.3 处理状态徽章；4.4 可选/可删
/// 标签；4.5 导航计数角标（glyph 叠自绘小角标，destructive 底白字）。
library;

import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart' as icons;
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../../l10n/app_localizations.dart';
import '../../theme/theme.dart';
import '../showcase_state.dart';

/// §4 徽章区。
Widget badgeSection(BuildContext context, ShowcaseState state, VoidCallback refresh) {
  final l10n = AppLocalizations.of(context)!;
  final scheme = prism.ColorScheme.of(context);
  final dark = prism.Theme.brightnessOf(context) == Brightness.dark;

  // §2.2a 语义色对：亮色用 Ink/Deep 档保对比度，暗色用本色。
  final jadePair = (
    color: EchoColors.jade.withValues(alpha: 0.15),
    foreground: dark ? EchoColors.jade : EchoColors.jadeDeep,
  );
  final slatePair = (
    color: EchoColors.slate.withValues(alpha: 0.15),
    foreground: dark ? EchoColors.slate : EchoColors.slateInk,
  );
  final dangerPair = (
    color: EchoColors.danger.withValues(alpha: 0.15),
    foreground: dark ? EchoColors.danger : EchoColors.dangerInk,
  );

  return prism.generateSection(
    title: '4 · 徽章区',
    items: [
      // 4.1 元数据标签：非交互、caption 字号、单行省略。
      Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          prism.MetaChip(label: '3 分钟'),
          prism.MetaChip(label: '12 条'),
        ],
      ),
      // 4.2 三分类状态徽章（TriageBadge 新形态，TonalChip 显式传色）。
      Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          // 待确认 = 蓝（primary 族，scheme 角色）。
          prism.TonalChip(
            label: l10n.statusPending,
            color: scheme.primaryContainer,
            foregroundColor: scheme.onPrimaryContainer,
          ),
          // 处理中 = 青灰（显式色，不走 ColorSchemeExtension.warning 库橙）。
          prism.TonalChip(
            label: l10n.statusProcessing,
            color: slatePair.color,
            foregroundColor: slatePair.foreground,
          ),
          // 已确认 · 正事 = 青瓷（显式色，不走 successContainer 库绿）。
          prism.TonalChip(
            label: l10n.statusConfirmed,
            color: jadePair.color,
            foregroundColor: jadePair.foreground,
          ),
          // 最近删除 = dangerInk（显式色）。
          prism.TonalChip(
            label: l10n.statusTrashed,
            color: dangerPair.color,
            foregroundColor: dangerPair.foreground,
          ),
          // 录制中 = 蓝实心底（recordingDeep + 白字 5.0:1；scheme.primary
          // 实心底白字仅 3.68:1，标签为 caption 级正文，P2b）。
          prism.TonalChip(
            label: '录制中',
            color: EchoColors.recordingDeep,
            foregroundColor: EchoColors.recordingOn,
          ),
        ],
      ),
      // 4.3 处理状态徽章（StatusBadge 新形态）：中性 MetaChip + TonalChip。
      Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          prism.MetaChip(label: l10n.statusRecorded),
          prism.MetaChip(label: l10n.statusDenoised),
          prism.TonalChip(
            label: l10n.statusTranscribed,
            color: scheme.primaryContainer,
            foregroundColor: scheme.onPrimaryContainer,
          ),
          prism.TonalChip(
            label: l10n.statusFailed,
            color: dangerPair.color,
            foregroundColor: dangerPair.foreground,
          ),
        ],
      ),
      // 4.4 可选 / 可删标签：选中填色、删除图标优先于点击。
      Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          prism.Chip(
            key: const Key('showcase-chip-selectable'),
            label: '正事',
            selected: state.chipSelected,
            onPressed: () {
              state.chipSelected = !state.chipSelected;
              refresh();
            },
          ),
          prism.Chip(key: const Key('showcase-chip-deletable'), label: '可删标签', onDeleted: () {}),
        ],
      ),
      // 4.5 导航计数角标：glyph 叠自绘小角标（数字 1 / 9+ / 无）。
      Row(
        children: [
          for (final (label, count) in [('1 条', 1), ('9+ 条', 12), ('无角标', 0)])
            Expanded(
              child: Column(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      icons.GlyphIcon(icons.Glyphs.pin, size: 22, color: scheme.onSurfaceVariant),
                      Positioned(right: -10, top: -6, child: _NavCountBadge(count: count)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    style: prism.AppTextStyle.caption2
                        .of(context)
                        .copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
        ],
      ),
    ],
    footer:
        '语义与旧 TriageBadge 一致（蓝=需动手、青瓷=已确认、青灰=处理中、'
        '红=删除）；色全部取自 scheme 语义角色或显式色，代码无裸色值；'
        '明暗两套下文字对比达标；角标 destructive 底白字、textScaler 2.0 不撑破',
  );
}

/// 4.5 自绘小角标：dangerInk 底 + 白字，两位及以上显示「9+」。
final class _NavCountBadge extends StatelessWidget {
  const _NavCountBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) {
      return const SizedBox.shrink();
    }
    final label = count >= 10 ? '9+' : '$count';
    return Container(
      constraints: const BoxConstraints(minWidth: 14, minHeight: 14),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: EchoColors.dangerInk,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 1,
        // 角标白字（UI.md §4.8「destructive 底白字」；Flutter 3.50 起
        // Colors 仅在 material 库导出，样张页不 import material，用
        // 字面白）。
        style: TextStyle(
          color: Color(0xFFFFFFFF),
          fontSize: 9,
          height: 1.2,
          fontWeight: FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
