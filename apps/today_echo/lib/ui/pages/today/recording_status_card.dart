/// 顶部录音状态卡：监听中 / 录音中（计时） / 已暂停（原因） / 已停止。
/// 录音中时整块变深色表面 + 蓝录制点 + 白波形与大号计时（「状态即颜色」），
/// 平时是暖纸上的细描边块。另有后处理「还有 N 段待处理」+「立即处理」，
/// 以及录制中的「结束本段」（波形下方右对齐，与 HUD 两态按钮对齐）。
///
/// 环 5 起：卡片重贴 Prism token（UI.md §3.2）——录音中的墨黑底由暗色
/// scheme 的 card 表面层级承接（inkBlock 语义，亮暗两主题都取暗色档，
/// 不新造独立色值）；停/听/暂停态 = 当前 scheme 的 card 表面层级 +
/// outlineVariant 描边；圆角走 AppCorner.lg。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../../l10n/app_localizations.dart';
import '../../providers/providers.dart';
import '../../theme/theme.dart';
import '../../widgets/format.dart';
import '../../widgets/live_waveform.dart';

/// 录音状态卡。
final class RecordingStatusCard extends ConsumerStatefulWidget {
  const RecordingStatusCard({super.key});

  @override
  ConsumerState<RecordingStatusCard> createState() => _RecordingStatusCardState();
}

final class _RecordingStatusCardState extends ConsumerState<RecordingStatusCard> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    EchoLog.debug('页面', '录音状态卡挂载');
  }

  @override
  void dispose() {
    EchoLog.debug('页面', '录音状态卡卸载');
    _ticker?.cancel();
    super.dispose();
  }

  void _ensureTicker(RecorderStatus status) {
    final needsTick = status.phase == RecorderPhase.recording;
    if (needsTick && _ticker == null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) {
          setState(() {});
        }
      });
    } else if (!needsTick && _ticker != null) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  Future<void> _toggle(RecorderController controller, RecorderStatus status) async {
    // 暂停态（磁盘 / 权限 / 模型）点按钮是「继续听」，不是先停再开。
    final starting = status.phase == RecorderPhase.stopped || status.phase == RecorderPhase.paused;
    EchoLog.info('界面', '状态卡点击${starting ? '开始监听' : '停止监听'}（当前=${status.phase.name}）');
    try {
      if (starting) {
        await controller.startListening();
      } else {
        await controller.stopListening();
      }
    } catch (error, stackTrace) {
      EchoLog.error('页面', '状态卡切换监听失败', error, stackTrace);
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    final statusAsync = ref.watch(recorderStatusProvider);
    final pipeline = ref.watch(pipelineProgressProvider).value ?? PipelineProgress.idle;
    final controller = ref.watch(recorderControllerProvider);
    final status = statusAsync.value ?? RecorderStatus.stopped;
    _ensureTicker(status);

    final recording = status.phase == RecorderPhase.recording;
    // 录音中的深色表面（UI.md §3.2 inkBlock 语义）：取暗色 scheme 的
    // card 表面层级，亮暗两主题下都是墨黑底；上面的文字用该 scheme 的
    // onSurface（近白），不散落独立色值。
    final darkScheme = prism.ColorScheme.dark();
    final surface = recording
        ? prism.SurfaceLevel.card.colorOf(darkScheme)
        : prism.SurfaceLevel.card.colorOf(scheme);
    final onSurface = recording ? darkScheme.onSurface : scheme.onSurface;
    final muted = recording ? darkScheme.onSurface.withValues(alpha: 0.7) : scheme.onSurfaceVariant;
    final accent = scheme.primary;

    final (String title) = switch (status.phase) {
      RecorderPhase.stopped => (l10n.recorderStopped),
      RecorderPhase.listening => (l10n.recorderListening),
      RecorderPhase.recording => (l10n.recorderRecording),
      RecorderPhase.paused => (l10n.recorderPaused),
    };

    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: prism.AppRadius.all(prism.AppCorner.lg),
        border: recording ? null : Border.all(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                // 录制点：录音中蓝常亮（无呼吸动画，呼吸只在 HUD），监听中暖灰常亮。
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: recording
                        ? accent
                        : status.phase == RecorderPhase.listening
                        ? scheme.onSurfaceVariant
                        : scheme.outlineVariant,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
                // Expanded：标题盒子占满剩余空间（文字左对齐），把计时/
                // 开关推到卡内右缘。不要与 Spacer 并存——两者都是 flex 子
                // 元素，会把剩余空间对半分，按钮就悬在卡片中间
                // （2026-10-15 截图反馈的「麦克风居中」根因）。
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: prism.AppTextStyle.body
                        .of(context, emphasized: true)
                        .copyWith(color: onSurface),
                  ),
                ),
                if (recording && status.segmentStartedAt != null)
                  Text(
                    formatDuration(DateTime.now().difference(status.segmentStartedAt!)),
                    // 计时数字：等宽 + tabular figures，页面级显式样式
                    // （UI.md §2.3 计时/数字读数用 JetBrains Mono）。
                    style: TextStyle(
                      fontSize: 24,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      color: onSurface,
                      fontFamily: EchoFonts.mono,
                      fontFamilyFallback: EchoFonts.monoFallback,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                const SizedBox(width: 16),
                // 大开关按钮。暂停态显示「开始监听」图标，与 _toggle 的行为一致。
                prism.IconButton.filled(
                  key: const Key('toggle-listening'),
                  tooltip:
                      status.phase == RecorderPhase.stopped || status.phase == RecorderPhase.paused
                      ? l10n.startListening
                      : l10n.stopListening,
                  style: prism.ButtonStyle.from(
                    backgroundColor: recording
                        // 字面白（本文件不 import material；深底上的白内容）。
                        ? const Color(0x1FFFFFFF)
                        : scheme.primaryContainer,
                    foregroundColor: recording ? const Color(0xFFFFFFFF) : scheme.primary,
                  ),
                  onPressed: () => _toggle(controller, status),
                  icon: Icon(
                    status.phase == RecorderPhase.stopped || status.phase == RecorderPhase.paused
                        ? LucideIcons.mic
                        : LucideIcons.circleStop,
                    semanticLabel:
                        status.phase == RecorderPhase.stopped ||
                            status.phase == RecorderPhase.paused
                        ? l10n.startListening
                        : l10n.stopListening,
                  ),
                ),
              ],
            ),
            if (status.phase == RecorderPhase.listening ||
                status.phase == RecorderPhase.recording) ...[
              const SizedBox(height: 16),
              LiveWaveform(key: ValueKey('waveform-${status.phase.name}')),
            ],
            // 结束本段：收尾当前片段、不打断监听（与 HUD 的两态按钮对齐，
            // key 平行命名 hud-finish-segment）。不放标题行——计时 + 按钮 +
            // 开关都是定宽集群，textScaler 2.0 + 360 窄宽实测右溢出 118px
            // （收紧间距/字号补不回），故独立成行右对齐保住不溢出。
            if (recording) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: prism.TextButton.icon(
                  key: const Key('card-finish-segment'),
                  style: prism.ButtonStyle.from(
                    // 字面白 70%（深色表面上的次级文字/按钮，UI.md §3.2 口径）。
                    foregroundColor: const Color(0xB3FFFFFF),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: () {
                    EchoLog.info('界面', '状态卡点击「结束本段」');
                    unawaited(
                      controller.finishSegment().catchError((Object error, StackTrace stackTrace) {
                        EchoLog.error('页面', '结束本段失败', error, stackTrace);
                        Error.throwWithStackTrace(error, stackTrace);
                      }),
                    );
                  },
                  icon: Icon(LucideIcons.square, size: 14, semanticLabel: l10n.finishSegment),
                  label: Text(l10n.finishSegment),
                ),
              ),
            ],
            if (status.phase == RecorderPhase.paused && status.pauseReason != null) ...[
              const SizedBox(height: 12),
              Text(
                l10n.pauseReason(status.pauseReason!),
                style: prism.AppTextStyle.subheadline.of(context).copyWith(color: muted),
              ),
            ],
            if (pipeline.pending > 0) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.pendingSegments(pipeline.pending),
                      style: prism.AppTextStyle.subheadline.of(context).copyWith(color: muted),
                    ),
                  ),
                  prism.TextButton(
                    key: const Key('process-now'),
                    // 录音态卡面是墨黑深底（亮暗两主题都取暗色 scheme 的
                    // card 表面 = surfaceContainer 0xFF121212，UI.md §3.2
                    // inkBlock 语义）：全局 TextButton 前景按页面主题取档
                    // （亮色 = recordingInk 深蓝 / 暗色 = recordingInkDark
                    // 亮蓝），落在深底上——亮色主题的 Ink 深蓝会过暗，此处
                    // 显式换暗色表面适用档 recordingInkDark（0xFF60A5FA，
                    // 对录音卡卡面 0xFF121212 7.37:1、对暗色 card 表面
                    // 0x22262F 5.96:1，均 ≥4.5:1，换蓝复检 P2）；非录音态
                    // 走全局亮暗配对档（亮色 recordingInk / 暗色
                    // recordingInkDark）。
                    style: recording
                        ? prism.ButtonStyle.from(foregroundColor: EchoColors.recordingInkDark)
                        : null,
                    onPressed: pipeline.isBusy
                        ? null
                        : () {
                            EchoLog.info('界面', '状态卡点击「立即处理」（待处理 ${pipeline.pending}）');
                            ref.read(pipelineControllerProvider).runNow();
                          },
                    child: Text(l10n.processNow),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
