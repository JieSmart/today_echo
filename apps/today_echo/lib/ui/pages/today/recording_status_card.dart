/// 顶部录音状态卡：监听中 / 录音中（计时） / 已暂停（原因） / 已停止，
/// 一个大开关按钮；另有后处理进度「还有 N 段待处理」+「立即处理」。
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
    if (status.phase == RecorderPhase.stopped) {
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

    final (String title, Color accent) = switch (status.phase) {
      RecorderPhase.stopped => (l10n.recorderStopped, scheme.onSurfaceVariant),
      RecorderPhase.listening => (l10n.recorderListening, scheme.primary),
      RecorderPhase.recording => (l10n.recorderRecording, EchoColors.recording),
      RecorderPhase.paused => (l10n.recorderPaused, scheme.tertiary),
    };

    return Card(
      color: status.phase == RecorderPhase.recording
          ? EchoColors.recording.withValues(alpha: 0.08)
          : null,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (status.phase == RecorderPhase.recording)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: Icon(LucideIcons.mic, size: 20, color: EchoColors.recording),
                            ),
                          Text(title, style: Theme.of(context).textTheme.titleLarge),
                        ],
                      ),
                      if (status.phase == RecorderPhase.recording &&
                          status.segmentStartedAt != null)
                        Text(
                          l10n.elapsed(
                            formatDuration(DateTime.now().difference(status.segmentStartedAt!)),
                          ),
                          style: Theme.of(context).textTheme.bodyLarge
                              ?.copyWith(color: EchoColors.recording, fontWeight: FontWeight.w600),
                        ),
                      if (status.phase == RecorderPhase.paused && status.pauseReason != null)
                        Text(
                          l10n.pauseReason(status.pauseReason!),
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                    ],
                  ),
                ),
                // 大开关按钮。
                IconButton.filledTonal(
                  key: const Key('toggle-listening'),
                  tooltip: status.phase == RecorderPhase.stopped
                      ? l10n.startListening
                      : l10n.stopListening,
                  iconSize: 36,
                  style: IconButton.styleFrom(
                    backgroundColor: status.phase == RecorderPhase.stopped
                        ? scheme.primaryContainer
                        : EchoColors.recording.withValues(alpha: 0.15),
                  ),
                  onPressed: () => _toggle(controller, status),
                  icon: Icon(
                    status.phase == RecorderPhase.stopped
                        ? LucideIcons.mic
                        : LucideIcons.circleStop,
                    color: status.phase == RecorderPhase.stopped
                        ? scheme.primary
                        : EchoColors.recording,
                    semanticLabel: status.phase == RecorderPhase.stopped
                        ? l10n.startListening
                        : l10n.stopListening,
                  ),
                ),
              ],
            ),
            if (status.phase == RecorderPhase.listening ||
                status.phase == RecorderPhase.recording) ...[
              const SizedBox(height: 12),
              LiveWaveform(key: ValueKey('waveform-${status.phase.name}')),
            ],
            if (pipeline.pending > 0) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: Text(l10n.pendingSegments(pipeline.pending))),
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
