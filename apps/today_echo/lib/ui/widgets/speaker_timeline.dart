/// 说话人时间轴：把一段录音按总时长等比铺成一条细带，每句转写按其说话人
/// 颜色画在对应位置上，下方图例给出每个说话人的累计发言时长。
/// 灯下誊写基调：细条 + 低饱和色块，无渐变无装饰；色块可点（详情页跳播）。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../theme/theme.dart';
import 'format.dart';

/// 说话人标签的低饱和循环色（文字稿行内标签与时间轴共用同一套，单一来源）。
const speakerPalette = <Color>[
  Color(0xFF9FB4C7),
  Color(0xFFA9C4B4),
  Color(0xFFC9B48A),
  Color(0xFFB7A9C7),
  Color(0xFFC7A9A9),
];

/// 说话人编号 → 颜色（编号已重排为连续 1..K，取模循环五色即可）。
Color speakerPaletteColor(int speaker) => speakerPalette[(speaker - 1) % speakerPalette.length];

final class SpeakerTimeline extends StatelessWidget {
  const SpeakerTimeline({required this.utterances, required this.total, this.onSeek, super.key});

  final List<Utterance> utterances;

  /// 片段总时长（时间轴的 100% 刻度；个别句子超出时以最后一句为准）。
  final Duration total;

  /// 点色块跳播（详情页传播放器 seek；卡片内不传即不可点）。
  final ValueChanged<Duration>? onSeek;

  @override
  Widget build(BuildContext context) {
    if (utterances.isEmpty) {
      return const SizedBox.shrink();
    }
    var span = total;
    for (final utterance in utterances) {
      if (utterance.end > span) {
        span = utterance.end;
      }
    }
    if (span <= Duration.zero) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Strip(utterances: utterances, span: span, onSeek: onSeek),
        const SizedBox(height: 6),
        _Legend(utterances: utterances),
      ],
    );
  }
}

/// 时间带：底轨 + 每句一个色块，位置与宽度按句的起止等比换算。
final class _Strip extends StatelessWidget {
  const _Strip({required this.utterances, required this.span, required this.onSeek});

  final List<Utterance> utterances;
  final Duration span;
  final ValueChanged<Duration>? onSeek;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final spanMs = span.inMilliseconds;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return SizedBox(
          height: 12,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // 底轨：无转写覆盖的区间也能看出整段范围。
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              for (final utterance in utterances)
                Positioned(
                  left: (utterance.start.inMilliseconds / spanMs * width).clamp(0.0, width),
                  width: ((utterance.end - utterance.start).inMilliseconds / spanMs * width).clamp(
                    3.0,
                    width,
                  ),
                  top: 2,
                  bottom: 2,
                  child: _Block(
                    utterance: utterance,
                    tooltip:
                        '${formatDuration(utterance.start)} – ${formatDuration(utterance.end)}',
                    onTap: onSeek == null ? null : () => onSeek!(utterance.start),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// 单个色块：有说话人用低饱和循环色，未归属用中性灰。
final class _Block extends StatelessWidget {
  const _Block({required this.utterance, required this.tooltip, required this.onTap});

  final Utterance utterance;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = utterance.speaker == null
        ? scheme.onSurfaceVariant.withValues(alpha: 0.35)
        : speakerPaletteColor(utterance.speaker!);
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
        ),
      ),
    );
  }
}

/// 图例：按首次出现顺序列出每个说话人的累计发言时长（未归属句不入图例）。
final class _Legend extends StatelessWidget {
  const _Legend({required this.utterances});

  final List<Utterance> utterances;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    // 有序去重 + 累计发言时长。
    final order = <int>[];
    final totals = <int, Duration>{};
    for (final utterance in utterances) {
      final speaker = utterance.speaker;
      if (speaker == null) {
        continue;
      }
      if (!totals.containsKey(speaker)) {
        order.add(speaker);
        totals[speaker] = Duration.zero;
      }
      final piece = utterance.duration;
      if (!piece.isNegative) {
        totals[speaker] = totals[speaker]! + piece;
      }
    }
    if (order.isEmpty) {
      return const SizedBox.shrink();
    }
    return Wrap(
      spacing: 14,
      runSpacing: 4,
      children: [
        for (final speaker in order)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: speakerPaletteColor(speaker),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 5),
              Text(
                l10n.speakerLabel(speaker),
                style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(width: 6),
              Text(
                formatDuration(totals[speaker]!),
                style: text.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontFamily: EchoFonts.mono,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
      ],
    );
  }
}
