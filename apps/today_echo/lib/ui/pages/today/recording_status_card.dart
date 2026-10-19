/// 顶部录音状态卡：监听中 / 录音中（计时） / 已暂停（原因） / 已停止。
/// 录音中时整块变成墨黑底 + 红橙录制点 + 白波形与大号计时（「状态即颜色」），
/// 平时是暖纸上的细描边块。另有后处理「还有 N 段待处理」+「立即处理」，
/// 以及录制中的「结束本段」（波形下方右对齐，与 HUD 两态按钮对齐）。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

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
  void dispose() {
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
    if (status.phase == RecorderPhase.stopped || status.phase == RecorderPhase.paused) {
      await controller.startListening();
    } else {
      await controller.stopListening();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final statusAsync = ref.watch(recorderStatusProvider);
    final pipeline = ref.watch(pipelineProgressProvider).value ?? PipelineProgress.idle;
    final controller = ref.watch(recorderControllerProvider);
    final status = statusAsync.value ?? RecorderStatus.stopped;
    _ensureTicker(status);

    final recording = status.phase == RecorderPhase.recording;
    final palette = context.echo;
    final (String title, Color accent) = switch (status.phase) {
      RecorderPhase.stopped => (l10n.recorderStopped, scheme.onSurfaceVariant),
      RecorderPhase.listening => (l10n.recorderListening, scheme.onSurfaceVariant),
      RecorderPhase.recording => (l10n.recorderRecording, palette.accent),
      RecorderPhase.paused => (l10n.recorderPaused, scheme.onSurfaceVariant),
    };

    return Container(
      decoration: BoxDecoration(
        color: recording ? palette.inkBlock : scheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: recording ? null : Border.all(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                // 录制点：录音中红橙呼吸，监听中暖灰常亮。
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: recording
                        ? palette.accent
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
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: recording ? Colors.white : scheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (recording && status.segmentStartedAt != null)
                  Text(
                    formatDuration(DateTime.now().difference(status.segmentStartedAt!)),
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                const SizedBox(width: 16),
                // 大开关按钮。暂停态显示「开始监听」图标，与 _toggle 的行为一致。
                IconButton.filledTonal(
                  key: const Key('toggle-listening'),
                  tooltip:
                      status.phase == RecorderPhase.stopped || status.phase == RecorderPhase.paused
                      ? l10n.startListening
                      : l10n.stopListening,
                  style: IconButton.styleFrom(
                    backgroundColor: recording
                        ? Colors.white.withValues(alpha: 0.12)
                        : scheme.primaryContainer,
                  ),
                  onPressed: () => _toggle(controller, status),
                  icon: Icon(
                    status.phase == RecorderPhase.stopped || status.phase == RecorderPhase.paused
                        ? LucideIcons.mic
                        : LucideIcons.circleStop,
                    color: recording ? Colors.white : scheme.primary,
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
                child: TextButton.icon(
                  key: const Key('card-finish-segment'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    foregroundColor: Colors.white70,
                  ),
                  onPressed: () => unawaited(controller.finishSegment()),
                  icon: Icon(LucideIcons.square, size: 14, semanticLabel: l10n.finishSegment),
                  label: Text(l10n.finishSegment),
                ),
              ),
            ],
            if (status.phase == RecorderPhase.paused && status.pauseReason != null) ...[
              const SizedBox(height: 12),
              Text(
                l10n.pauseReason(status.pauseReason!),
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: recording ? Colors.white70 : scheme.onSurfaceVariant),
              ),
            ],
            if (pipeline.pending > 0) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.pendingSegments(pipeline.pending),
                      style: TextStyle(color: recording ? Colors.white70 : scheme.onSurfaceVariant),
                    ),
                  ),
                  TextButton(
                    key: const Key('process-now'),
                    onPressed: pipeline.isBusy
                        ? null
                        : () => ref.read(pipelineControllerProvider).runNow(),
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
