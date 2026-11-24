/// 三分类状态徽标：录制中（蓝）/ 处理中（青灰）/ 待确认（蓝）/
/// 已确认·正事（青瓷）/ 最近删除（红）。
/// 对应原型 ui-core.jsx 的 StatusChip + styles.css .st-* 色板。
///
/// 环 5 起内部改由 Prism TonalChip 实现（UI.md §4.8）：状态色语义的
/// 唯一下沉点——待确认/录制中 = primary 族（scheme 角色）、处理中 =
/// 青灰显式色、已确认 = 青瓷显式色、最近删除 = dangerInk 显式色，
/// 不取 ColorSchemeExtension（success 库绿 / warning 库橙 / destructive
/// iOS 红）。对外 API 不变，页面零改动。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../l10n/app_localizations.dart';
import '../theme/theme.dart';

/// 显示 [TriageStatus] 的小圆角徽标（带状态点）。
final class TriageBadge extends StatelessWidget {
  const TriageBadge({super.key, required this.status, this.small = false});

  final TriageStatus status;

  /// 更紧凑的变体（TonalChip 已是 caption 紧凑形态，两档一致）。
  final bool small;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    final dark = prism.Theme.brightnessOf(context) == Brightness.dark;
    final label = switch (status) {
      TriageStatus.processing => l10n.statusProcessing,
      TriageStatus.pending => l10n.statusPending,
      TriageStatus.confirmed => l10n.statusConfirmed,
      TriageStatus.rejected => l10n.statusTrashed,
    };
    // 状态色语义（UI.md §4.8 / §2.2a）：
    // 待确认 = primary 族（需你动手）、处理中 = 青灰、已确认 = 青瓷、
    // 最近删除 = dangerInk；亮色用 Deep/Ink 档保对比度，暗色用本色。
    final (Color color, Color foreground) = switch (status) {
      TriageStatus.processing => (
        EchoColors.slate.withValues(alpha: 0.15),
        dark ? EchoColors.slate : EchoColors.slateInk,
      ),
      TriageStatus.pending => (scheme.primaryContainer, scheme.onPrimaryContainer),
      TriageStatus.confirmed => (
        EchoColors.jade.withValues(alpha: 0.15),
        dark ? EchoColors.jade : EchoColors.jadeDeep,
      ),
      TriageStatus.rejected => (
        EchoColors.danger.withValues(alpha: 0.15),
        dark ? EchoColors.danger : EchoColors.dangerInk,
      ),
    };
    // 语义 label 由辅助技术读取（与旧自绘版的 Semantics 包装同语义）。
    return Semantics(
      label: label,
      child: prism.TonalChip(label: label, color: color, foregroundColor: foreground),
    );
  }
}

/// 录制中徽标（LiveClip 用，蓝实心底 = recordingDeep + 白字）。
///
/// 底色不用 scheme.primary：白字对 0xFF3B82F6 仅 3.68:1，TonalChip 标签
/// 是 caption 级正文，须 recordingDeep 实心底（白字 5.0:1，P2b / §3.1）。
final class LiveBadge extends StatelessWidget {
  const LiveBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return prism.TonalChip(
      label: l10n.statusLive,
      color: EchoColors.recordingDeep,
      foregroundColor: EchoColors.recordingOn,
    );
  }
}
