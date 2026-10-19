/// 三分类状态徽标：录制中（琥珀）/ 处理中（青灰）/ 待确认（琥珀）/
/// 已确认·正事（青瓷）/ 最近删除（红）。
/// 对应原型 ui-core.jsx 的 StatusChip + styles.css .st-* 色板。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../theme/theme.dart';

/// 显示 [TriageStatus] 的小圆角徽标（带状态点）。
final class TriageBadge extends StatelessWidget {
  const TriageBadge({super.key, required this.status, this.small = false});

  final TriageStatus status;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final text = Theme.of(context).textTheme;
    final label = switch (status) {
      TriageStatus.processing => l10n.statusProcessing,
      TriageStatus.pending => l10n.statusPending,
      TriageStatus.confirmed => l10n.statusConfirmed,
      TriageStatus.rejected => l10n.statusTrashed,
    };
    // 状态色语义（DESIGN.md §2 / 原型 .st-*）：
    // accent=录制与主动（pending 也属「需要你动手」；随主题变体换成琥珀/靛青），
    // 青瓷=确认，青灰=处理中，红=最近删除。
    final palette = context.echo;
    final (fg, bg) = switch (status) {
      TriageStatus.processing => (EchoColors.slate, EchoColors.slate.withValues(alpha: 0.13)),
      TriageStatus.pending => (palette.accentOnSurface, palette.accent.withValues(alpha: 0.13)),
      TriageStatus.confirmed => (
        Theme.of(context).brightness == Brightness.dark ? EchoColors.jade : EchoColors.jadeDeep,
        EchoColors.jade.withValues(alpha: 0.12),
      ),
      TriageStatus.rejected => (EchoColors.danger, EchoColors.danger.withValues(alpha: 0.12)),
    };
    return Semantics(
      label: label,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: small ? 6 : 8, vertical: small ? 1 : 1.5),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
            Text(label, style: (small ? text.labelSmall : text.labelSmall)?.copyWith(color: fg)),
          ],
        ),
      ),
    );
  }
}

/// 录制中徽标（LiveClip 用，accent + 呼吸点由父级动画实现）。
final class LiveBadge extends StatelessWidget {
  const LiveBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final text = Theme.of(context).textTheme;
    final palette = context.echo;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1.5),
      decoration: BoxDecoration(
        color: palette.accent.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(color: palette.accent, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(l10n.statusLive, style: text.labelSmall?.copyWith(color: palette.accentOnSurface)),
        ],
      ),
    );
  }
}
