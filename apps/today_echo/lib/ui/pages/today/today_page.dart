/// 「今日」页：录音状态卡 + 日期切换 + 当天时间轴。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers/providers.dart';
import '../../widgets/format.dart';
import '../../widgets/status_badge.dart';
import 'date_switcher.dart';
import 'recording_status_card.dart';

/// 首页。
final class TodayPage extends ConsumerWidget {
  const TodayPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final day = ref.watch(selectedDayProvider);
    final recordings = ref.watch(recordingsOfDayProvider(day));

    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const RecordingStatusCard(),
              const SizedBox(height: 16),
              DateSwitcher(day: day),
              const SizedBox(height: 8),
              recordings.when(
                loading: () => const Center(
                  child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()),
                ),
                error: (error, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text('${AppLocalizations.of(context)!.loadFailed}: $error'),
                  ),
                ),
                data: (list) => _Timeline(recordings: list),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final class _Timeline extends StatelessWidget {
  const _Timeline({required this.recordings});

  final List<Recording> recordings;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (recordings.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Center(
          child: Column(
            children: [
              Icon(LucideIcons.mic, size: 40, color: Theme.of(context).colorScheme.outline),
              const SizedBox(height: 8),
              Text(l10n.emptyDay),
            ],
          ),
        ),
      );
    }
    // repository 保证按开始时间升序返回。
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [for (final recording in recordings) _TimelineTile(recording: recording)],
    );
  }
}

final class _TimelineTile extends StatelessWidget {
  const _TimelineTile({required this.recording});

  final Recording recording;

  @override
  Widget build(BuildContext context) {
    final timeText = '${formatClock(recording.startedAt)} – ${formatClock(recording.endedAt)}';
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        leading: Text(
          formatClock(recording.startedAt),
          style: Theme.of(context).textTheme.titleSmall,
        ),
        title: Text('$timeText · ${formatDuration(recording.duration)}'),
        subtitle: recording.error == null
            ? null
            : Text(recording.error!, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: StatusBadge(status: recording.status),
        onTap: () => context.push('/segment/${Uri.encodeComponent(recording.id)}'),
      ),
    );
  }
}
