/// 「归置」页：三分类的落地处——待确认（疑似正事，等你判定）与最近删除（可恢复，到期彻底删除）。
/// 交互基准：docs/今日回响 产品设计原型/app/screens-sort.jsx。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers/providers.dart';
import '../../theme/theme.dart';
import '../../widgets/format.dart';
import '../../widgets/page_layout.dart';
import '../../widgets/triage_badge.dart';
import '../today/clip_card.dart';

/// 归置页。
final class SortPage extends ConsumerStatefulWidget {
  const SortPage({super.key});

  @override
  ConsumerState<SortPage> createState() => _SortPageState();
}

final class _SortPageState extends ConsumerState<SortPage> {
  int _tab = 0; // 0 待确认 / 1 最近删除

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final pending = ref.watch(pendingClipsProvider);
    final trashed = ref.watch(trashedClipsProvider);
    final confirmedCount = ref.watch(confirmedCountProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tabSort)),
      body: SafeArea(
        child: PageFrame(
          child: PagePadding(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.sortSubtitle,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 16),
                // Tab 行：下划线指示，计数徽标用琥珀色数字（原型 .tabs/.tnum）。
                Row(
                  children: [
                    _TabButton(
                      label: l10n.sortTabPending,
                      count: pending.maybeWhen(data: (l) => l.length, orElse: () => 0),
                      selected: _tab == 0,
                      onTap: () => setState(() => _tab = 0),
                    ),
                    const SizedBox(width: 22),
                    _TabButton(
                      label: l10n.sortTabTrash,
                      count: trashed.maybeWhen(data: (l) => l.length, orElse: () => 0),
                      selected: _tab == 1,
                      onTap: () => setState(() => _tab = 1),
                    ),
                  ],
                ),
                const Divider(height: 1),
                const SizedBox(height: 16),
                Expanded(
                  child: _tab == 0
                      ? _PendingTab(clips: pending)
                      : _TrashTab(clips: trashed, confirmedCount: confirmedCount),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

final class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
              if (count > 0) ...[
                const SizedBox(width: 5),
                Text(
                  '$count',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: EchoColors.recording,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          // 选中下划线（原型 .tabs button.on::after）。
          Container(
            height: 2,
            width: 40,
            decoration: BoxDecoration(
              color: selected ? EchoColors.recording : Colors.transparent,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ],
      ),
    );
  }
}

/// 待确认列表：ClipCard 展开文字稿 + 「是正事，参与总结 / 不是正事」。
final class _PendingTab extends StatelessWidget {
  const _PendingTab({required this.clips});

  final AsyncValue<List<Recording>> clips;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return clips.maybeWhen(
      loading: () => const Center(
        child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()),
      ),
      orElse: () => const SizedBox.shrink(),
      data: (list) {
        if (list.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 44),
              child: Column(
                children: [
                  Icon(LucideIcons.check, size: 26, color: Theme.of(context).colorScheme.outline),
                  const SizedBox(height: 12),
                  Text(
                    l10n.sortPendingEmpty,
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          );
        }
        return ListView.builder(
          itemCount: list.length + 1,
          itemBuilder: (context, index) {
            if (index == list.length) {
              return Padding(
                padding: const EdgeInsets.only(top: 14, bottom: 8),
                child: Center(
                  child: Text(
                    l10n.sortPendingNote,
                    style: Theme.of(context).textTheme.labelSmall
                        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
                ),
              );
            }
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ClipCard(recording: list[index]),
            );
          },
        );
      },
    );
  }
}

/// 最近删除卡片：标题行 + 到期倒计时进度条 + 首句预览 + 恢复/立即彻底删除/查看文字稿。
final class _TrashCard extends ConsumerStatefulWidget {
  const _TrashCard({required this.recording});

  final Recording recording;

  @override
  ConsumerState<_TrashCard> createState() => _TrashCardState();
}

final class _TrashCardState extends ConsumerState<_TrashCard> {
  bool _showTranscript = false;

  /// 彻底删除不可恢复：先确认再删。
  Future<void> _confirmPurge(BuildContext context, String recordingId) async {
    final l10n = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.purgeConfirmTitle),
        content: Text(l10n.purgeConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            key: const Key('confirm-purge'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: EchoColors.danger),
            child: Text(l10n.deleteClipNow),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(triageActionsProvider).deleteNow(recordingId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final recording = widget.recording;
    final schedule = recording.trashSchedule;
    final daysLeft = schedule?.daysLeft ?? 0;
    final fraction = schedule?.fractionLeft ?? 0;
    final transcriptAsync = ref.watch(transcriptProvider(recording.id));
    final peek = transcriptAsync.maybeWhen(
      data: (t) => t?.utterances.firstOrNull?.text,
      orElse: () => null,
    );

    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(17, 13, 17, 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '${formatClock(recording.startedAt)} – ${formatClock(recording.endedAt)}',
                  style: text.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontFamily: EchoFonts.mono,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const Spacer(),
                TriageBadge(status: recording.triage),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              recording.title ?? l10n.statusTrashed,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
            ),
            // 到期倒计时进度条（原型 .trash-meter：3px 高、红色、剩余比例）。
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 220),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: SizedBox(
                  height: 3,
                  child: LinearProgressIndicator(
                    value: fraction.clamp(0.02, 1.0),
                    minHeight: 3,
                    backgroundColor: scheme.outlineVariant,
                    valueColor: const AlwaysStoppedAnimation(EchoColors.danger),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.daysLeftToPurge(daysLeft),
              style: text.labelSmall?.copyWith(color: EchoColors.danger),
            ),
            if (peek != null) ...[
              const SizedBox(height: 6),
              Text(
                peek,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  key: const Key('recover-clip'),
                  onPressed: () => ref.read(triageActionsProvider).recover(recording.id),
                  icon: const Icon(LucideIcons.undo2, size: 12),
                  label: Text(l10n.recoverClip),
                ),
                OutlinedButton.icon(
                  key: const Key('purge-clip'),
                  onPressed: () => _confirmPurge(context, recording.id),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: scheme.brightness == Brightness.dark
                        ? EchoColors.danger
                        : EchoColors.dangerInk,
                    side: BorderSide(color: EchoColors.danger.withValues(alpha: 0.45)),
                  ),
                  icon: const Icon(LucideIcons.x, size: 12),
                  label: Text(l10n.deleteClipNow),
                ),
                TextButton(
                  onPressed: () => setState(() => _showTranscript = !_showTranscript),
                  child: Text(_showTranscript ? l10n.hideTranscript : l10n.viewTranscript),
                ),
              ],
            ),
            if (_showTranscript)
              transcriptAsync.maybeWhen(
                data: (t) => t == null
                    ? const SizedBox.shrink()
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 8),
                          Divider(height: 1, color: scheme.outlineVariant),
                          const SizedBox(height: 8),
                          for (final line in t.utterances)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Text(
                                line.speaker == null
                                    ? line.text
                                    : l10n.speakerLine(line.speaker!, line.text),
                                style: text.bodySmall,
                              ),
                            ),
                        ],
                      ),
                orElse: () => const SizedBox.shrink(),
              ),
          ],
        ),
      ),
    );
  }
}

/// 最近删除列表：到期倒计时进度条 + 恢复 / 立即彻底删除 + 查看文字稿。
final class _TrashTab extends StatelessWidget {
  const _TrashTab({required this.clips, required this.confirmedCount});

  final AsyncValue<List<Recording>> clips;
  final AsyncValue<int> confirmedCount;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return clips.maybeWhen(
      loading: () => const Center(
        child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()),
      ),
      orElse: () => const SizedBox.shrink(),
      data: (list) {
        if (list.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 44),
              child: Column(
                children: [
                  Icon(LucideIcons.trash2, size: 26, color: Theme.of(context).colorScheme.outline),
                  const SizedBox(height: 12),
                  Text(
                    l10n.sortTrashEmpty,
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          );
        }
        return ListView.builder(
          itemCount: list.length + 1,
          itemBuilder: (context, index) {
            if (index == list.length) {
              return Padding(
                padding: const EdgeInsets.only(top: 14, bottom: 8),
                child: Center(
                  child: Text(
                    l10n.sortTrashNote,
                    style: Theme.of(context).textTheme.labelSmall
                        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
                ),
              );
            }
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _TrashCard(recording: list[index]),
            );
          },
        );
      },
    );
  }
}
