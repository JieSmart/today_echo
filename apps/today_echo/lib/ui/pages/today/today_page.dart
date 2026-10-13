/// 「今日」页：录音状态卡 + 日期切换 + 当天时间轴。
/// 窄屏单栏上下排；宽屏（≥ 840）左固定状态栏、右时间轴双栏版式。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers/providers.dart';
import '../../theme/theme.dart';
import '../../widgets/format.dart';
import '../../widgets/page_layout.dart';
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
    final wide = isWideContent(context);

    final statusColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const RecordingStatusCard(),
        const SizedBox(height: 16),
        DateSwitcher(day: day),
      ],
    );

    final timeline = recordings.when(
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
    );

    return SafeArea(
      child: PageFrame(
        child: PagePadding(
          // 窄屏整体可滚动：文字放大 200% 时状态栏与时间轴一起滚动不溢出。
          child: wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 380, child: statusColumn),
                    const SizedBox(width: 32),
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [timeline],
                        ),
                      ),
                    ),
                  ],
                )
              : ListView(
                  children: [
                    statusColumn,
                    const SizedBox(height: 8),
                    timeline,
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
              Text(l10n.emptyDay, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ],
          ),
        ),
      );
    }
    // repository 保证按开始时间升序返回；行式列表，留白分隔不用卡片。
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
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => context.push('/segment/${Uri.encodeComponent(recording.id)}'),
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
            child: Row(
              children: [
                SizedBox(
                  width: 56,
                  child: Text(
                    formatClock(recording.startedAt),
                    style: text.titleSmall?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        formatDuration(recording.duration),
                        style: text.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      if (recording.error != null)
                        Text(
                          recording.error!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall?.copyWith(color: EchoColors.error),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                StatusBadge(status: recording.status),
                const SizedBox(width: 4),
                Icon(LucideIcons.chevronRight, size: 18, color: scheme.outline),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
