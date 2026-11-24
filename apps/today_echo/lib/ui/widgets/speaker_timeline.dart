/// 说话人时间轴：把一段录音按总时长等比铺成一条**播放进度带**，每句转写按
/// 其说话人颜色画在对应位置上；点按 / 横向拖动带上任意位置即跳转到该时刻，
/// 有播放进度时以琥珀色播放头指示当前位置。
/// 灯下誊写基调：细条 + 低饱和色块，无渐变无装饰；不设图例——57 个说话人
/// 的累计时长墙证明图例在真实数据下不可用（2026-10-23 用户走查）。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../theme/theme.dart';

/// 说话人编号 → 颜色（编号已重排为连续 1..K，取模循环五色即可）。
/// 色板本体是 EchoColors.speakerPalette——品牌色只在 theme.dart 定义，
/// 此处只提供取用入口，文字稿行内标签与时间轴共用。
Color speakerPaletteColor(int speaker) =>
    EchoColors.speakerPalette[(speaker - 1) % EchoColors.speakerPalette.length];

final class SpeakerTimeline extends StatelessWidget {
  const SpeakerTimeline({
    required this.utterances,
    required this.total,
    this.onSeek,
    this.position,
    super.key,
  });

  final List<Utterance> utterances;

  /// 片段总时长（进度带的 100% 刻度；个别句子超出时以最后一句为准）。
  final Duration total;

  /// 点按 / 拖动进度带跳转（详情页传播放器 seek；卡片内传「带 ?t= 跳详情页」）。
  final ValueChanged<Duration>? onSeek;

  /// 当前播放位置（画播放头；卡片内无播放器则不传）。
  final Duration? position;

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
    final scheme = prism.ColorScheme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        // 近零宽（列表滚动回收 / 折叠动画中）不画，也避开 clamp(3.0, width)
        // 在 width < 3 时的非法区间。
        if (width < 4) {
          return const SizedBox.shrink();
        }
        void seekToX(double dx) {
          final seek = onSeek;
          if (seek == null) {
            return;
          }
          seek(span * (dx / width).clamp(0.0, 1.0));
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: onSeek == null ? null : (details) => seekToX(details.localPosition.dx),
          onHorizontalDragStart: onSeek == null
              ? null
              : (details) => seekToX(details.localPosition.dx),
          onHorizontalDragUpdate: onSeek == null
              ? null
              : (details) => seekToX(details.localPosition.dx),
          child: SizedBox(
            height: 14,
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
                    left: (utterance.start.inMilliseconds / span.inMilliseconds * width).clamp(
                      0.0,
                      width,
                    ),
                    width:
                        ((utterance.end - utterance.start).inMilliseconds /
                                span.inMilliseconds *
                                width)
                            .clamp(3.0, width),
                    top: 2,
                    bottom: 2,
                    child: Container(
                      decoration: BoxDecoration(
                        color: utterance.speaker == null
                            ? scheme.onSurfaceVariant.withValues(alpha: 0.35)
                            : speakerPaletteColor(utterance.speaker!),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                if (position case final played?) ...[
                  if (played > Duration.zero && played <= span)
                    Positioned(
                      left:
                          ((played.inMilliseconds / span.inMilliseconds) * width).clamp(
                            0.0,
                            width,
                          ) -
                          1,
                      top: 0,
                      bottom: 0,
                      width: 2,
                      child: Container(
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          borderRadius: BorderRadius.circular(1),
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
