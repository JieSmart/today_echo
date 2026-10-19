/// 隐私流向图：麦克风 → 降噪后音频 → 本机（音频只到这里）→ 仅文字 → 你配置的大模型。
/// 对应原型 ui-core.jsx 的 PrivacyFlow 与 styles.css 的 .pflow/.pf-node/.pf-arrow；
/// 窄屏（compact=true）改纵向排列。
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../l10n/app_localizations.dart';
import '../theme/theme.dart';

/// 横向（窄屏纵向）隐私流向图。
final class PrivacyFlowWidget extends StatelessWidget {
  const PrivacyFlowWidget({super.key, this.compact = false});

  /// 紧凑（纵向）版式：手机宽度或窄卡片里用。
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final jade = dark ? EchoColors.jade : EchoColors.jadeDeep;
    final muted = scheme.onSurfaceVariant;
    final tinyStyle = text.labelSmall?.copyWith(color: muted) ?? const TextStyle(fontSize: 10);

    // 节点本体（不自带 Expanded；是否拉伸由版式决定）。
    Widget node({required Widget title, required String desc, Color? borderColor, Color? tint}) =>
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: tint ?? scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: borderColor ?? scheme.outlineVariant),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DefaultTextStyle.merge(
                style: text.labelLarge?.copyWith(fontWeight: FontWeight.w500),
                child: title,
              ),
              const SizedBox(height: 4),
              Text(desc, style: text.bodySmall?.copyWith(color: muted, height: 1.65)),
            ],
          ),
        );

    Widget titleRow(IconData icon, String label, {Widget? trailing}) => Row(
      children: [
        Icon(icon, size: 15),
        const SizedBox(width: 8),
        Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis)),
        // trailing 也给弹性约束：大字号下不把行撑爆。
        if (trailing != null) Flexible(child: trailing),
      ],
    );

    Widget arrow({required List<Widget> labels}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(compact ? LucideIcons.arrowDown : LucideIcons.arrowRight, size: 13, color: muted),
          for (final label in labels) Padding(padding: const EdgeInsets.only(top: 3), child: label),
        ],
      ),
    );

    final mic = node(
      title: titleRow(LucideIcons.mic, l10n.privacyFlowMic),
      desc: l10n.privacyFlowMicDesc,
    );
    final local = node(
      title: titleRow(
        LucideIcons.lock,
        l10n.privacyFlowLocalTitle,
        trailing: Text(
          l10n.privacyFlowAudioOnlyHere,
          style: text.labelSmall?.copyWith(color: jade),
        ),
      ),
      desc: compact ? l10n.privacyFlowLocalDescCompact : l10n.privacyFlowLocalDesc,
      borderColor: EchoColors.jade.withValues(alpha: 0.35),
      tint: EchoColors.jade.withValues(alpha: 0.08),
    );
    final remote = node(
      title: titleRow(LucideIcons.cloud, l10n.privacyFlowRemoteTitle),
      desc: l10n.privacyFlowRemoteDesc,
      borderColor: context.echo.accent.withValues(alpha: 0.3),
    );
    final audioArrow = arrow(labels: [Text(l10n.privacyDenoisedAudio, style: tinyStyle)]);
    final textArrow = arrow(
      labels: [
        Text(l10n.privacyFlowOnlyText, style: text.labelSmall?.copyWith(color: jade)),
        Text(l10n.privacyFlowWhenSummary, style: tinyStyle),
      ],
    );

    if (compact) {
      return Column(
        key: const Key('privacy-flow'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [mic, audioArrow, local, textArrow, remote],
      );
    }
    // 横向版式：节点用固定宽度（而不是 Expanded 平分），再交给横向滚动。
    // 之前嵌在设置页右列（约 500px）时三节点被压到各 ~150px，中文说明
    // 一字一行；固定宽度后最窄也保持可读，放不下时横向滚动查看。
    return SingleChildScrollView(
      key: const Key('privacy-flow'),
      scrollDirection: Axis.horizontal,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(width: 200, child: mic),
            audioArrow,
            SizedBox(width: 300, child: local),
            textArrow,
            SizedBox(width: 200, child: remote),
          ],
        ),
      ),
    );
  }
}
