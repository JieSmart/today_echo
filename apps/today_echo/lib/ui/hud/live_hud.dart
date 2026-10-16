/// 录制 HUD 小窗：主窗口收起后的常驻迷你界面（监听 / 录制状态 + 波形 +
/// 最近两行转写 + 停止按钮 + 「打开主窗口」）。整个 HUD 可点击恢复主窗口，
/// 也可整窗拖动（[onStartDrag] 在 pan 起手时触发 AppKit 的
/// performWindowDragWithEvent:，去边框后无标题栏的替代移动方式）。
///
/// 视觉遵循 DESIGN.md「灯下誊写」：暗色用 surfaceDark 底 + lineSoft 描边
/// radius 16，亮色用 paper 底 + paperHairline 描边；无投影。语义色严格按
/// §2.8：琥珀（录制·主动）只出现在录制点 / 录制计时，青瓷（监听·确认）
/// 只出现在监听点，亮色一律用 Ink/Deep 档保对比度。
///
/// 「最近两行转写」：数据来自 [liveTranscriptProvider]（引擎的流式识别，
/// 末尾一条 partial 行随说话逐字更新），空时显示占位文案；HUD 单行省略，
/// 完整时间线在主窗「今天」页。
///
/// 窗口形态（2026-10-15 重写）：本组件渲染进官方 windowing API 的独立
/// HUD 窗口（见 ui/hud_window_root.dart），不再是主窗收起形态。
/// 已知限制：windowing API 无 alwaysOnTop，HUD 不能置顶（用户拍板接受）。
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
import '../widgets/format.dart';
import '../widgets/live_waveform.dart';

/// HUD 状态点的尺寸（比状态卡的 10px 再小一号，适配紧凑窗）。
const _dotSize = 8.0;

/// 录制 HUD 小窗。
final class LiveHud extends ConsumerStatefulWidget {
  const LiveHud({super.key, required this.onRestoreMain, this.onStartDrag});

  /// 点击 HUD（或「打开主窗口」按钮）后恢复主窗口的回调。
  final VoidCallback onRestoreMain;

  /// 拖动（pan）起手回调：触发整窗拖动（HUD 去系统边框后无标题栏，
  /// 整窗可拖是唯一的移动方式，接线见 ui/hud_window_root.dart）。
  final VoidCallback? onStartDrag;

  @override
  ConsumerState<LiveHud> createState() => _LiveHudState();
}

// 呼吸控制器随录制状态反复建/拆（停止后再录制要建第二个），必须用
// TickerProviderStateMixin：SingleTickerProviderStateMixin 一生只发一个
// ticker，旧控制器 dispose 后也不重置，第二次建即抛 multiple tickers。
final class _LiveHudState extends ConsumerState<LiveHud>
    with TickerProviderStateMixin {
  Timer? _ticker;
  AnimationController? _breath;
  bool _hovered = false;

  @override
  void dispose() {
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
      _breath = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 900),
      )..repeat(reverse: true);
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
    final status =
        ref.watch(recorderStatusProvider).value ?? RecorderStatus.stopped;
    _syncAnimation(status);

    // 语义色按 §2.8：录制 = 琥珀（亮色用 Deep/Ink 档保对比度），
    // 监听 = 青瓷；其余状态回到中性灰。
    final (String title, Widget dot, Color accentText) = switch (status.phase) {
      RecorderPhase.recording => (
        l10n.recorderRecording,
        _dot(
          dark ? EchoColors.recording : EchoColors.recordingDeep,
          dark ? EchoColors.recordingDeep : EchoColors.recording,
        ),
        dark ? EchoColors.recording : EchoColors.recordingInk,
      ),
      RecorderPhase.listening => (
        l10n.recorderListening,
        _dot(
          dark ? EchoColors.jade : EchoColors.jadeDeep,
          scheme.outlineVariant,
        ),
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

    // 最近两行转写（时间升序，取末尾两条）；空流时显示占位文案。
    // LiveUtterance 契约落地后取 .text；HUD 单行省略，partial 行尾不加
    // 光标（紧凑窗省空间，主窗时间线负责完整呈现）。
    final utterances =
        ref.watch(liveTranscriptProvider).value ?? const <LiveUtterance>[];
    final recent = utterances.length > 2
        ? utterances.sublist(utterances.length - 2)
        : utterances;
    final lines = [for (final u in recent) u.text];

    final borderColor = _hovered
        ? (dark ? EchoColors.line : scheme.outline)
        : (dark ? EchoColors.lineSoft : EchoColors.paperHairline);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        key: const Key('live-hud'),
        onTap: widget.onRestoreMain,
        // 整窗拖动：位移超过 touch slop 后 pan 在手势竞技场胜出，触发
        // 窗口拖动（performWindowDragWithEvent:）。竞技场语义：
        // 原地松手 → tap 胜出 → 恢复主窗（onTap，不触发拖动）；位移超
        // slop → pan 胜出 → tap 被否决（拖动路径不会误触恢复）；按钮自身
        // 的 tap（结束本段 / 停止监听 / 打开主窗口）在无位移时照常胜出，
        // 从按钮上起手拖动也会拖窗——整窗可拖，符合需求。
        onPanStart: (_) => widget.onStartDrag?.call(),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          margin: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            // 无边框悬浮块视觉：暗色 surfaceDark 底，亮色 paper 底，无投影。
            color: dark ? EchoColors.surfaceDark : EchoColors.paper,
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
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (status.phase == RecorderPhase.recording &&
                        status.segmentStartedAt != null)
                      Text(
                        // clock.now()：走 package:clock 的 zone clock，测试
                        // （fakeAsync）里随 pump 推进，可断言计时递增。
                        formatDuration(
                          clock.now().difference(status.segmentStartedAt!),
                        ),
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
                // ③ 最近两行转写（降级：空流时占位文案）；暂停时优先显示
                // 暂停原因一行小字（HUD 不展示波形，原因要留在视野里）。
                Expanded(
                  child:
                      status.phase == RecorderPhase.paused &&
                          status.pauseReason != null
                      ? Text(
                          l10n.pauseReason(status.pauseReason!),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        )
                      : lines.isEmpty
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
                      : Column(
                          key: const Key('hud-transcript'),
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final (index, line) in lines.indexed) ...[
                              if (index > 0) const SizedBox(height: 4),
                              Text(
                                line,
                                key: Key('hud-transcript-$index'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: scheme.onSurface),
                              ),
                            ],
                          ],
                        ),
                ),
                // ④ 底部按钮行：左侧停止按钮组（监听中只有「停止监听」；
                // 录制中加「结束本段」=收尾当前片段不打断监听），右侧恢复
                // 主窗口（点 HUD 本体等效）。停止按钮包 Wrap：textScaler
                // 放大时按按钮折行，不横向溢出（300 紧凑窗）。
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
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                foregroundColor: scheme.onSurfaceVariant,
                              ),
                              onPressed: () => unawaited(
                                ref
                                    .read(recorderControllerProvider)
                                    .finishSegment(),
                              ),
                              icon: Icon(
                                LucideIcons.square,
                                size: 14,
                                semanticLabel: l10n.finishSegment,
                              ),
                              label: Text(l10n.finishSegment),
                            ),
                          if (status.phase != RecorderPhase.stopped)
                            TextButton.icon(
                              key: const Key('hud-stop-listening'),
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                foregroundColor: scheme.onSurface,
                              ),
                              onPressed: () => unawaited(
                                ref
                                    .read(recorderControllerProvider)
                                    .stopListening(),
                              ),
                              icon: Icon(
                                LucideIcons.circleStop,
                                size: 14,
                                semanticLabel: l10n.stopListening,
                              ),
                              label: Text(l10n.stopListening),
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
