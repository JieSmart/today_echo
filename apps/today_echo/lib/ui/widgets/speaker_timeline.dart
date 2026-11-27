/// 说话人时间轴：把一段录音按总时长等比铺成一条**播放进度带**，每句转写按
/// 其说话人颜色画在对应位置上；已播区间叠加 primary 半透明进度层、播放头
/// 竖线 + 圆形把手指示当前位置，把手可拖动（拖动中只更新预览、松手才真正
/// seek，上方浮出时间气泡），带内其余位置点按 / 横向拖动即跳转到该时刻。
/// 细条 + 低饱和色块、无渐变无装饰；不设图例——57 个说话人
/// 的累计时长墙证明图例在真实数据下不可用（2026-10-23 用户走查）。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../l10n/app_localizations.dart';
import '../theme/theme.dart';
import 'format.dart';

/// 说话人编号 → 颜色（编号已重排为连续 1..K，取模循环五色即可）。
/// 色板本体是 EchoColors.speakerPalette——品牌色只在 theme.dart 定义，
/// 此处只提供取用入口，文字稿行内标签与时间轴共用。
Color speakerPaletteColor(int speaker) =>
    EchoColors.speakerPalette[(speaker - 1) % EchoColors.speakerPalette.length];

/// 进度带条高（视觉条带；把手命中区另扩到 [_hitHeight]）。
const double _stripHeight = 14;

/// 把手命中区高度：触控下限 40（条带本身保持细，热区透明扩展）。
const double _hitHeight = 40;

/// 播放头竖线宽与把手直径。
const double _headWidth = 2;
const double _handleSize = 12;

/// 已播进度层的不透明度：叠在说话人色块上「加亮已播」而非盖死，
/// 色块信息仍可辨（亮暗两档同值，蓝 20% 对两种底都可读）。
const double _playedOverlayAlpha = 0.20;

/// 把手悬停放大系数与描边宽。
const double _hoverScale = 1.25;
const double _handleStrokeWidth = 1.5;

final class SpeakerTimeline extends StatefulWidget {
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
  State<SpeakerTimeline> createState() => _SpeakerTimelineState();
}

final class _SpeakerTimelineState extends State<SpeakerTimeline> {
  /// 拖动中的预览位置（比例 0..1）：非空表示正在拖动，播放头与进度层
  /// 画预览值，时间气泡跟随；松手才回调 [SpeakerTimeline.onSeek]。
  double? _dragFraction;

  bool _hovering = false;

  /// 拖动 / 点按落点 → 目标时刻（由 [SpeakerTimeline.span] 等比换算）。
  Duration _fractionToSpan(double fraction, Duration span) => span * fraction.clamp(0.0, 1.0);

  void _endDrag() {
    if (_dragFraction != null) {
      setState(() => _dragFraction = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.utterances.isEmpty) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context)!;
    var span = widget.total;
    for (final utterance in widget.utterances) {
      if (utterance.end > span) {
        span = utterance.end;
      }
    }
    if (span <= Duration.zero) {
      return const SizedBox.shrink();
    }
    final scheme = prism.ColorScheme.of(context);
    final enabled = widget.onSeek != null;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        // 近零宽（列表滚动回收 / 折叠动画中）不画，也避开 clamp(3.0, width)
        // 在 width < 3 时的非法区间。
        if (width < 4) {
          return const SizedBox.shrink();
        }
        final dragging = _dragFraction != null;
        // 进度层与播放头：拖动中取预览值，否则取播放位置（越界夹到端点；
        // 无播放位置但可 seek 时画在 0 处，卡片首次展开也看得到把手）。
        final fraction = dragging
            ? _dragFraction!
            : switch (widget.position) {
                final played? => (played.inMilliseconds / span.inMilliseconds).clamp(0.0, 1.0),
                _ when enabled => 0.0,
                _ => null,
              };

        Widget strip = SizedBox(
          height: _stripHeight,
          width: width,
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
              for (final utterance in widget.utterances)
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
              if (fraction case final played?) ...[
                // 已播进度层：primary 半透明叠在色块上，一眼看出已播/未播。
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: (played * width).clamp(0.0, width),
                  child: Container(
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: _playedOverlayAlpha),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
                // 播放头竖线（2px primary）。
                Positioned(
                  left: (played * width).clamp(0.0, width) - _headWidth / 2,
                  top: 0,
                  bottom: 0,
                  width: _headWidth,
                  child: Container(
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      borderRadius: BorderRadius.circular(1),
                    ),
                  ),
                ),
                // 拖动把手：圆形，与播放头一体；hover 放大、拖动中放大。
                Positioned(
                  left: (played * width).clamp(0.0, width) - _handleSize / 2,
                  top: _stripHeight / 2 - _handleSize / 2,
                  width: _handleSize,
                  height: _handleSize,
                  child: _TimelineHandle(
                    key: const Key('timeline-handle'),
                    active: dragging || _hovering,
                    primary: scheme.primary,
                    surface: scheme.surface,
                  ),
                ),
              ],
            ],
          ),
        );

        // 拖动中的时间气泡：浮在条带上方，位置跟随预览比例。
        if (dragging) {
          strip = Stack(
            clipBehavior: Clip.none,
            children: [
              strip,
              Positioned(
                left: (_dragFraction! * width).clamp(0.0, width),
                top: -24,
                child: FractionalTranslation(
                  translation: const Offset(-0.5, 0),
                  child: _TimeBubble(
                    label: formatDuration(_fractionToSpan(_dragFraction!, span)),
                    scheme: scheme,
                  ),
                ),
              ),
            ],
          );
        }

        Widget interactive = strip;
        if (enabled) {
          // 命中区：透明热区上下各扩约 13px（总 40px），触控下限达标；
          // 条带视觉保持 14px 细。
          interactive = MouseRegion(
            cursor: SystemMouseCursors.grab,
            onEnter: (_) => setState(() => _hovering = true),
            onExit: (_) => setState(() => _hovering = false),
            // 桌面悬停 / 触屏长按出「拖动定位」提示：可见把手之外再给一句
            // 明确文案，降低第一次用的门槛。语义标签由内层 Semantics 提供，
            // Tooltip 不重复进语义树。
            child: prism.Tooltip(
              message: l10n.timelineDragHint,
              excludeFromSemantics: true,
              child: Semantics(
                label: l10n.timelineDragHint,
                value: fraction == null ? null : formatDuration(_fractionToSpan(fraction, span)),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  // 带内点按：直接跳转（原行为保留）。
                  onTapUp: (details) {
                    final dx = details.localPosition.dx;
                    widget.onSeek!(_fractionToSpan(dx / width, span));
                  },
                  // 拖把手 / 带内横向拖动：先更新预览，松手才真正 seek
                  // （避免每帧 seek 把播放器打爆）。
                  onHorizontalDragStart: (details) {
                    setState(() {
                      _dragFraction = (details.localPosition.dx / width).clamp(0.0, 1.0);
                    });
                  },
                  onHorizontalDragUpdate: (details) {
                    setState(() {
                      _dragFraction = (details.localPosition.dx / width).clamp(0.0, 1.0);
                    });
                  },
                  onHorizontalDragEnd: (_) {
                    final fraction = _dragFraction;
                    _endDrag();
                    if (fraction != null) {
                      widget.onSeek!(_fractionToSpan(fraction, span));
                    }
                  },
                  onHorizontalDragCancel: _endDrag,
                  child: SizedBox(
                    height: _hitHeight,
                    child: Center(child: strip),
                  ),
                ),
              ),
            ),
          );
        }
        return interactive;
      },
    );
  }
}

/// 拖动把手：primary 实心圆 + surface 细描边（贴底轨时仍有轮廓），
/// hover / 拖动中放大一档并加深描边。
final class _TimelineHandle extends StatelessWidget {
  const _TimelineHandle({
    required this.active,
    required this.primary,
    required this.surface,
    super.key,
  });

  final bool active;
  final Color primary;
  final Color surface;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: active ? _hoverScale : 1.0,
      duration: const Duration(milliseconds: 100),
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: primary,
          border: Border.all(color: surface, width: active ? _handleStrokeWidth : 1),
        ),
      ),
    );
  }
}

/// 拖动时间气泡：反色小胶囊（同 prism Tooltip 配色口径），等宽数字。
final class _TimeBubble extends StatelessWidget {
  const _TimeBubble({required this.label, required this.scheme});

  final String label;
  final prism.ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    final dark = prism.Theme.brightnessOf(context) == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: dark ? scheme.onSurface : scheme.inverseSurface,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: prism.AppTextStyle.caption2
            .of(context)
            .copyWith(
              color: dark ? scheme.surface : scheme.onInverseSurface,
              fontFamily: EchoFonts.mono,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
      ),
    );
  }
}
