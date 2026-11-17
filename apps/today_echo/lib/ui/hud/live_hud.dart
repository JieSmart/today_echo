/// 录制 HUD 小窗：主窗口收起后的常驻迷你界面（监听 / 录制状态 + 波形 +
/// 滚动实时转写 + 「结束本段」按钮 + 「打开主窗口」）。整个 HUD 可点击恢复
/// 主窗口，
/// 也可整窗拖动（[onStartDrag] 在 pan 起手时触发 AppKit 的
/// performWindowDragWithEvent:，去边框后无标题栏的替代移动方式）。
///
/// 视觉遵循 DESIGN.md「灯下誊写」：暗色用 surfaceDark 底 + lineSoft 描边
/// radius 16，亮色用 paper 底 + paperHairline 描边；无投影。语义色严格按
/// §2.8：琥珀（录制·主动）只出现在录制点 / 录制计时，青瓷（监听·确认）
/// 只出现在监听点，亮色一律用 Ink/Deep 档保对比度。
///
/// 「滚动实时转写」：数据来自 [liveTranscriptProvider]（引擎的流式识别），
/// 贴底自动滚到最新行、partial 行亮色 + 打字光标（与主窗「今天」页时间线
/// 同口径）；空时显示占位文案。用户可上滚回看（暂停跟随），回到底部恢复
/// 自动跟随。
///
/// 窗口形态（2026-11-09 重写）：本组件渲染进 desktop_multi_window 的
/// 独立 HUD 子窗（同进程独立 engine，见 ui/hud/hud_sub_app.dart 与
/// platform/desktop 的守护/协议），不再是主窗收起形态。窗口无边框、
/// 背景透明、置顶（floating level），整窗可拖。
library;

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../l10n/app_localizations.dart';
import '../providers/providers.dart';
import '../theme/theme.dart';
import '../widgets/blinking_caret.dart';
import '../widgets/format.dart';
import '../widgets/live_waveform.dart';

/// HUD 状态点的尺寸（比状态卡的 10px 再小一号，适配紧凑窗）。
const _dotSize = 8.0;

/// 字幕区滚底判定阈值：距底部 [kHudStickBottomPx] 以内视为「贴底」，
/// 新行/partial 更新时自动滚底；用户上滚离开该范围后暂停跟随，回到底
/// 部恢复（与主窗时间线同口径的跟随策略）。
const kHudStickBottomPx = 24.0;

/// 录制 HUD 小窗。
final class LiveHud extends ConsumerStatefulWidget {
  const LiveHud({super.key, required this.onRestoreMain, this.onStartDrag});

  /// 右下「打开主窗口」按钮恢复主窗口的回调。
  final VoidCallback onRestoreMain;

  /// 拖动（pan）起手回调：经窗口私有通道触发 AppKit performDrag
  /// （整窗可拖是唯一的移动方式，原生接线见 macos/Runner/
  /// MainFlutterWindow.swift 的 startDrag handler）。
  final VoidCallback? onStartDrag;

  @override
  ConsumerState<LiveHud> createState() => _LiveHudState();
}

// 呼吸控制器随录制状态反复建/拆（停止后再录制要建第二个），必须用
// TickerProviderStateMixin：SingleTickerProviderStateMixin 一生只发一个
// ticker，旧控制器 dispose 后也不重置，第二次建即抛 multiple tickers。
final class _LiveHudState extends ConsumerState<LiveHud> with TickerProviderStateMixin {
  Timer? _ticker;
  AnimationController? _breath;
  bool _hovered = false;

  /// 字幕区滚动：贴底时自动滚到最新行；用户上滚（离开 [kHudStickBottomPx]
  /// 范围）后暂停跟随，手动回到底部恢复。
  final _scroll = ScrollController();
  bool _stickToBottom = true;

  /// 上次渲染的字幕签名（行数 + 末尾行文本 + partial 标记），用于判定
  /// 「内容变化了需要重滚」；空串表示空流。
  String _lastSignature = '';

  @override
  void initState() {
    super.initState();
    // 用户手动滚动：滚到距底部 kHudStickBottomPx 以内视为贴底（恢复
    // 自动跟随），离开则暂停跟随。
    _scroll.addListener(() {
      final position = _scroll.position;
      if (!position.hasContentDimensions) {
        return;
      }
      final distance = position.maxScrollExtent - position.pixels;
      _stickToBottom = distance <= kHudStickBottomPx;
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _ticker?.cancel();
    _breath?.dispose();
    super.dispose();
  }

  /// 同步录制期的驱动：计时每秒 tick，琥珀点呼吸循环。
  ///
  /// 在 build 里调用，只做字段增删不 setState（build 由状态流本身触发）；
  /// 呼吸动画不叠加 setState，点颜色经 AnimatedBuilder 局部重建。
  /// 「减少动态效果」开启时不启动呼吸（测试 pumpAndSettle 也能结束）。
  void _syncAnimation(RecorderStatus status) {
    final recording = status.phase == RecorderPhase.recording;
    if (recording && _ticker == null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) {
          setState(() {});
        }
      });
    } else if (!recording && _ticker != null) {
      _ticker?.cancel();
      _ticker = null;
    }

    final shouldBreath = recording && !MediaQuery.disableAnimationsOf(context);
    if (shouldBreath && _breath == null) {
      _breath = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
        ..repeat(reverse: true);
    } else if (!shouldBreath && _breath != null) {
      final controller = _breath!;
      _breath = null;
      controller.dispose();
    }
  }

  /// 状态点：录制中且有呼吸动画时用 AnimatedBuilder 插值琥珀 ↔ 琥珀深。
  Widget _dot(Color restingColor, Color pressedColor) {
    final breath = _breath;
    if (breath == null) {
      return Container(
        key: const Key('hud-status-dot'),
        width: _dotSize,
        height: _dotSize,
        decoration: BoxDecoration(color: restingColor, shape: BoxShape.circle),
      );
    }
    return AnimatedBuilder(
      key: const Key('hud-status-dot'),
      animation: breath,
      builder: (context, _) => Container(
        width: _dotSize,
        height: _dotSize,
        decoration: BoxDecoration(
          color: Color.lerp(restingColor, pressedColor, breath.value),
          shape: BoxShape.circle,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final status = ref.watch(recorderStatusProvider).value ?? RecorderStatus.stopped;
    _syncAnimation(status);

    // 语义色按 §2.8：录制 = accent（亮色用 Deep/Ink 档保对比度），
    // 监听 = 青瓷；其余状态回到中性灰。accent 随主色调变体变化。
    final palette = context.echo;
    final (String title, Widget dot, Color accentText) = switch (status.phase) {
      RecorderPhase.recording => (
        l10n.recorderRecording,
        _dot(
          dark ? palette.accent : palette.accentDeep,
          dark ? palette.accentDeep : palette.accent,
        ),
        palette.accentOnSurface,
      ),
      RecorderPhase.listening => (
        l10n.recorderListening,
        _dot(dark ? EchoColors.jade : EchoColors.jadeDeep, scheme.outlineVariant),
        dark ? EchoColors.jade : EchoColors.jadeDeep,
      ),
      RecorderPhase.paused => (
        l10n.recorderPaused,
        _dot(scheme.outlineVariant, scheme.outlineVariant),
        scheme.onSurfaceVariant,
      ),
      RecorderPhase.stopped => (
        l10n.recorderStopped,
        _dot(scheme.outlineVariant, scheme.outlineVariant),
        scheme.onSurfaceVariant,
      ),
    };

    // 全部实时转写行（时间升序）；空流时显示占位文案。partial 行（还在
    // 增长的那一句）用亮色 + 打字光标，已定稿行用次级色——与主窗「今天」
    // 页时间线同口径（DESIGN 灯下誊写：颜色是状态不是装饰）。
    final utterances = ref.watch(liveTranscriptProvider).value ?? const <LiveUtterance>[];

    // 内容变化（行数或末尾 partial 行文本）且当前贴底时，下一帧滚到最新
    // 行；用户上滚离开底部后暂停跟随，手动回到底部恢复。
    final signature = utterances.isEmpty
        ? ''
        : '${utterances.length}:${utterances.last.text}:${utterances.last.partial}';
    if (signature != _lastSignature) {
      _lastSignature = signature;
      if (_stickToBottom) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scroll.hasClients) {
            _scroll.jumpTo(_scroll.position.maxScrollExtent);
          }
        });
      }
    }

    final borderColor = _hovered ? (dark ? palette.line : scheme.outline) : palette.hairline;

    return MouseRegion(
      // 本体只剩整窗拖动手感：点按不再挂动作，click 光标只留给按钮
      // （TextButton 自带）。
      cursor: SystemMouseCursors.move,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        key: const Key('live-hud'),
        // 竞技场语义：no-op tap 必须在场。原地松手时竞技场没有胜者，sweep
        // 把胜利判给第一个成员——tap 不在场时 pan 会被判胜，点一下本体
        // 也会触发一次拖动通道（2026-11-11 门禁实测）。tap 在场保证原地
        // 松手 = 无动作；位移超 slop 后 pan 照常抢在 up 前胜出拖窗；
        // 恢复主窗只走右下「打开主窗口」按钮（2026-11-11 用户定：别
        // 「点哪儿都回主窗」）；按钮自身的 tap（结束本段 / 打开主窗口）
        // 在无位移时照常胜出，从按钮上起手拖动也会拖窗——整窗可拖。
        onTap: () {},
        onPanStart: (_) => widget.onStartDrag?.call(),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          margin: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            // 无边框悬浮块视觉：暗色 surface 底，亮色纸底，无投影。
            color: palette.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ① 状态行：状态点 + 标题 + （录制中的）等宽大号计时。
                Row(
                  children: [
                    dot,
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall
                            ?.copyWith(color: scheme.onSurface, fontWeight: FontWeight.w600),
                      ),
                    ),
                    if (status.phase == RecorderPhase.recording && status.segmentStartedAt != null)
                      Text(
                        // clock.now()：走 package:clock 的 zone clock，测试
                        // （fakeAsync）里随 pump 推进，可断言计时递增。
                        formatDuration(clock.now().difference(status.segmentStartedAt!)),
                        key: const Key('hud-timer'),
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: accentText,
                          fontWeight: FontWeight.w600,
                          fontFamily: EchoFonts.mono,
                          fontFamilyFallback: EchoFonts.monoFallback,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                // ② 实时电平波形（监听/录制中显示，暂停/停止隐藏）。
                const LiveWaveform(height: 26),
                const SizedBox(height: 8),
                // ③ 实时转写滚动区（降级：空流时占位文案）；暂停时优先
                // 显示暂停原因一行小字（HUD 不展示波形，原因要留在视野里）。
                // 贴底自动滚到最新行，用户上滚可回看（见 _scroll 监听）。
                Expanded(
                  child: status.phase == RecorderPhase.paused && status.pauseReason != null
                      ? Text(
                          l10n.pauseReason(status.pauseReason!),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        )
                      : utterances.isEmpty
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              LucideIcons.messageSquareText,
                              size: 13,
                              color: scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                l10n.hudTranscriptPlaceholder,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: scheme.onSurfaceVariant),
                              ),
                            ),
                          ],
                        )
                      : ListView.builder(
                          key: const Key('hud-transcript'),
                          controller: _scroll,
                          padding: EdgeInsets.zero,
                          // 行距 4（与旧 Column 一致）；partial 行亮色 +
                          // 光标，定稿行次级色。
                          itemCount: utterances.length,
                          itemBuilder: (context, index) {
                            final line = utterances[index];
                            return Padding(
                              padding: EdgeInsets.only(top: index > 0 ? 4 : 0),
                              child: Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: line.text,
                                      style: TextStyle(
                                        color: line.partial
                                            ? scheme.onSurface
                                            : scheme.onSurfaceVariant,
                                      ),
                                    ),
                                    if (line.partial)
                                      const WidgetSpan(
                                        alignment: PlaceholderAlignment.middle,
                                        child: BlinkingCaret(),
                                      ),
                                  ],
                                ),
                                key: Key('hud-transcript-$index'),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            );
                          },
                        ),
                ),
                // ④ 底部按钮行：左侧「结束本段」（仅录制中出现，收尾当前
                // 片段不打断监听），右侧恢复主窗口（恢复的唯一入口）。
                // 「停止监听」不放 HUD：一次误触 = 之后所有天静默无录音，
                // 代价过高（托盘菜单与主窗已有入口，BACKLOG W4）。
                // 「结束本段」包 Wrap：textScaler 放大时按按钮折行，不横向
                // 溢出（300 紧凑窗）。
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (status.phase == RecorderPhase.recording)
                            TextButton.icon(
                              key: const Key('hud-finish-segment'),
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                                foregroundColor: scheme.onSurfaceVariant,
                              ),
                              onPressed: () =>
                                  unawaited(ref.read(recorderControllerProvider).finishSegment()),
                              icon: Icon(
                                LucideIcons.square,
                                size: 14,
                                semanticLabel: l10n.finishSegment,
                              ),
                              label: Text(l10n.finishSegment),
                            ),
                        ],
                      ),
                    ),
                    TextButton.icon(
                      key: const Key('hud-restore'),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        foregroundColor: scheme.onSurfaceVariant,
                      ),
                      onPressed: widget.onRestoreMain,
                      icon: Icon(
                        LucideIcons.panelLeftOpen,
                        size: 14,
                        semanticLabel: l10n.openMainWindow,
                      ),
                      label: Text(l10n.openMainWindow),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
