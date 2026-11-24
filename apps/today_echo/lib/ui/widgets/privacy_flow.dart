/// 隐私流向图：麦克风 → 降噪后音频 → 本机（音频不出第三方）→ 仅文字 → 你配置的大模型。
/// 对应原型 ui-core.jsx 的 PrivacyFlow 与 styles.css 的 .pflow/.pf-node/.pf-arrow。
///
/// 版式按「自身可用宽度」决定（不读窗口宽度）：三张节点各保住可读宽度时横排，
/// 否则改纵向堆叠。此前的横排版是固定节点宽 + 横向滚动，嵌在引导正文（720）
/// 或设置页半列（~520）里时右半截被裁掉——macOS 滚动条默认不可见，用户看不到
/// 还有内容。隐私承诺必须任何尺寸下都完整可见，所以这里自适应横 / 纵两版。
library;

import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../l10n/app_localizations.dart';
import '../theme/theme.dart';

/// 横排时每条箭头的固定占位宽（箭头图标 + 居中标签，长标签自行折行）。
const _arrowWidth = 104.0;

/// 横排时三张节点的合计最小宽度（单张约 160），再窄中文说明就一字一行了。
const _minNodesWidth = 480.0;

/// 横排所需的最小可用宽度：三张节点 + 两条箭头（688）。
const _horizontalMinWidth = _minNodesWidth + _arrowWidth * 2;

/// 横排时节点宽度配比：本机节点说明最长，多分一成宽。
const _localFlex = 0.4;
const _sideFlex = 0.3;

/// 横排时节点说明最多排这么多行。超过说明该宽度下横排已把文字挤成高柱
/// （英文文案尤其明显），宁可变纵向。
const _maxHorizontalLines = 6;

/// 该文案在 [maxWidth] 内排几行（按当前文字缩放实际测量）。
int _lineCount(String value, TextStyle? style, double maxWidth, TextScaler scaler) {
  final painter = TextPainter(
    text: TextSpan(text: value, style: style),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  )..layout(maxWidth: maxWidth);
  final lines = painter.computeLineMetrics().length;
  painter.dispose();
  return lines;
}

/// 横向（窄处纵向）隐私流向图。
final class PrivacyFlowWidget extends StatelessWidget {
  const PrivacyFlowWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    final dark = prism.Theme.brightnessOf(context) == Brightness.dark;
    final jade = dark ? EchoColors.jade : EchoColors.jadeDeep;
    final muted = scheme.onSurfaceVariant;
    final tinyStyle = prism.AppTextStyle.caption2.of(context).copyWith(color: muted);

    // 节点本体（宽度由版式给定）。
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
                style: prism.AppTextStyle.subheadline
                    .of(context)
                    .copyWith(fontWeight: FontWeight.w500),
                child: title,
              ),
              const SizedBox(height: 4),
              Text(
                desc,
                style: prism.AppTextStyle.caption1.of(context).copyWith(color: muted, height: 1.65),
              ),
            ],
          ),
        );

    Widget titleRow(IconData icon, String label, {Widget? trailing}) => Row(
      children: [
        Icon(icon, size: 15),
        const SizedBox(width: 8),
        Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis)),
        // trailing 也给弹性约束：大字号 / 窄节点下不把行撑爆。
        if (trailing != null) Flexible(child: trailing),
      ],
    );

    Widget micNode() =>
        node(title: titleRow(LucideIcons.mic, l10n.privacyFlowMic), desc: l10n.privacyFlowMicDesc);

    Widget localNode({required bool horizontal}) => node(
      title: titleRow(
        LucideIcons.lock,
        l10n.privacyFlowLocalTitle,
        trailing: Text(l10n.privacyFlowAudioOnlyHere, style: tinyStyle.copyWith(color: jade)),
      ),
      desc: horizontal ? l10n.privacyFlowLocalDesc : l10n.privacyFlowLocalDescCompact,
      borderColor: EchoColors.jade.withValues(alpha: 0.35),
      tint: EchoColors.jade.withValues(alpha: 0.08),
    );

    Widget remoteNode() => node(
      title: titleRow(LucideIcons.cloud, l10n.privacyFlowRemoteTitle),
      desc: l10n.privacyFlowRemoteDesc,
      // 琥珀描边（§2.2a：亮色用 Ink 档保对比，暗色用本色）。
      borderColor: (dark ? EchoColors.recording : EchoColors.recordingInk).withValues(alpha: 0.3),
    );

    // 横排箭头：图标在上、标签在下，整列垂直居中。
    Widget arrowAcross(List<Widget> labels) => SizedBox(
      width: _arrowWidth,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(LucideIcons.arrowRight, size: 13, color: muted),
          for (final label in labels) Padding(padding: const EdgeInsets.only(top: 3), child: label),
        ],
      ),
    );

    // 纵向箭头：向下图标与标签同一行，放不下时由 Wrap 折行。
    Widget arrowDown(List<Widget> labels) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 2,
        children: [
          Icon(LucideIcons.arrowDown, size: 13, color: muted),
          ...labels,
        ],
      ),
    );

    final audioLabels = [
      Text(l10n.privacyDenoisedAudio, textAlign: TextAlign.center, style: tinyStyle),
    ];
    final textLabels = [
      Text(
        l10n.privacyFlowOnlyText,
        textAlign: TextAlign.center,
        style: tinyStyle.copyWith(color: jade),
      ),
      Text(l10n.privacyFlowWhenSummary, textAlign: TextAlign.center, style: tinyStyle),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth;
        // 阈值随文字放大抬高：字号翻倍时横排会把每张节点压成一条窄柱，
        // 不如改纵向、让说明按整行宽排版。用 13px 正文的缩放比做代表值，
        // 非线性字号缩放下比固定取 scale(1) 更贴近实际排版。
        final scaler = MediaQuery.textScalerOf(context);
        final scale = scaler.scale(13) / 13;
        var horizontal = available.isFinite && available >= _horizontalMinWidth * scale;
        final nodesWidth = available - _arrowWidth * 2;
        final micWidth = nodesWidth * _sideFlex;
        final localWidth = nodesWidth * _localFlex;
        final remoteWidth = nodesWidth * _sideFlex;
        // 宽度只是第一道闸：文案长的语言（英文）在同样的宽度下会被排成
        // 一根高柱，所以再实测三段说明各自占几行，超限同样改纵向。
        if (horizontal) {
          const nodePadding = 14.0 * 2;
          final descStyle = prism.AppTextStyle.caption1
              .of(context)
              .copyWith(color: muted, height: 1.65);
          final pairs = [
            (l10n.privacyFlowMicDesc, micWidth),
            (l10n.privacyFlowLocalDesc, localWidth),
            (l10n.privacyFlowRemoteDesc, remoteWidth),
          ];
          for (final (desc, width) in pairs) {
            if (_lineCount(desc, descStyle, width - nodePadding, scaler) > _maxHorizontalLines) {
              horizontal = false;
              break;
            }
          }
        }
        if (!horizontal) {
          return Column(
            key: const Key('privacy-flow'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              micNode(),
              arrowDown(audioLabels),
              localNode(horizontal: false),
              arrowDown(textLabels),
              remoteNode(),
            ],
          );
        }
        // 横排：三张节点按 3:4:3 分掉宽度（本机说明最长），箭头占固定宽。
        // 宽度写死成 SizedBox 而不是 Expanded——IntrinsicHeight 估算固有高度时
        // 用的是父级可用宽，flex 子级的实际宽度更窄，估出的高度会偏小导致文字
        // 被截；固定宽度让它按真实宽度算高，三张描边块才能等高且完整。
        return IntrinsicHeight(
          key: const Key('privacy-flow'),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(width: micWidth, child: micNode()),
              arrowAcross(audioLabels),
              SizedBox(width: localWidth, child: localNode(horizontal: true)),
              arrowAcross(textLabels),
              SizedBox(width: remoteWidth, child: remoteNode()),
            ],
          ),
        );
      },
    );
  }
}
