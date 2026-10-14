/// 搜索页：搜索框 → 文字稿全文检索（300ms 防抖），命中词高亮；
/// 结果对齐原型 screens-search.jsx：按天分组，组内按片段聚合卡片
/// （片段标题 + 时长/说话人 + 命中句预览 + 展开全部 + 「N 处命中」），
/// 点击命中句进片段详情并定位（?t=positionMs）。
/// 宽屏（≥ 840）左固定搜索栏、右结果列表；窄屏上下排。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers/providers.dart';
import '../../theme/theme.dart';
import '../../widgets/format.dart';
import '../../widgets/page_layout.dart';

/// 搜索防抖时长。
const searchDebounce = Duration(milliseconds: 300);

/// 搜索页。
final class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

final class _SearchPageState extends ConsumerState<SearchPage> {
  Timer? _debounce;
  String _query = '';

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(searchDebounce, () {
      if (mounted) {
        setState(() => _query = value.trim());
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final wide = isWideContent(context);

    final field = TextField(
      key: const Key('search-field'),
      decoration: InputDecoration(
        hintText: l10n.searchHint,
        prefixIcon: const Icon(Icons.search, semanticLabel: 'search'),
        border: const OutlineInputBorder(),
      ),
      onChanged: _onChanged,
    );

    final results = _query.isEmpty
        ? Center(child: Text(l10n.searchTooShort))
        : _SearchResults(query: _query);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tabSearch)),
      body: SafeArea(
        child: PageFrame(
          child: PagePadding(
            child: wide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 380, child: field),
                      const SizedBox(width: 32),
                      Expanded(child: results),
                    ],
                  )
                : Column(
                    children: [
                      field,
                      const SizedBox(height: 16),
                      Expanded(child: results),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

final class _SearchResults extends ConsumerWidget {
  const _SearchResults({required this.query});

  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final results = ref.watch(searchResultsProvider(query));

    return results.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(child: Text('${l10n.loadFailed}: $error')),
      data: (entries) {
        if (entries.isEmpty) {
          return Center(child: Text(l10n.searchEmpty));
        }
        return _GroupedResults(entries: entries, query: query);
      },
    );
  }
}

/// 一个片段的全部命中：同一 recordingId 的命中句聚在一起。
final class _ClipHits {
  const _ClipHits({required this.recording, required this.entries});

  final Recording recording;
  final List<SearchEntry> entries;
}

/// 按天分组的结果列表：天组头（10月13日 · 星期一）→ 片段卡片。
final class _GroupedResults extends StatelessWidget {
  const _GroupedResults({required this.entries, required this.query});

  final List<SearchEntry> entries;
  final String query;

  /// 按片段聚合，再按天分组；天倒序（最新在前），组内保持检索排序。
  List<MapEntry<DateTime, List<_ClipHits>>> _group() {
    final byRecording = <String, _ClipHits>{};
    for (final entry in entries) {
      final recording = entry.recording;
      // 片段已删除（recording 为 null）时无法聚合与跳转，跳过。
      if (recording == null) {
        continue;
      }
      byRecording
          .putIfAbsent(entry.hit.recordingId, () => _ClipHits(recording: recording, entries: []))
          .entries
          .add(entry);
    }
    final byDay = <DateTime, List<_ClipHits>>{};
    for (final clip in byRecording.values) {
      // 组内命中句按出现顺序（utterance 开始时间）排，预览取最前面的句子。
      clip.entries.sort((a, b) => a.hit.utterance.start.compareTo(b.hit.utterance.start));
      final startedAt = clip.recording.startedAt;
      final day = DateTime(startedAt.year, startedAt.month, startedAt.day);
      byDay.putIfAbsent(day, () => []).add(clip);
    }
    final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
    return [for (final day in days) MapEntry(day, byDay[day]!)];
  }

  @override
  Widget build(BuildContext context) {
    final groups = _group();
    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        for (final group in groups) ...[
          _DayHeader(day: group.key),
          for (final clip in group.value) _ClipHitCard(clip: clip, query: query),
        ],
      ],
    );
  }
}

/// 天组头（原型 .day-sep）：`10月13日 · 星期一` 样式（MMMEd 跟随 locale）。
final class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 4),
      child: Semantics(
        header: true,
        child: Text(
          formatDate(day, locale: Localizations.localeOf(context).toString()),
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            color: scheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

/// 片段命中卡片：头部（标题 + 时长/说话人 + N 处命中）+ 命中句预览
/// （前 2 句，点击展开全部）+ 每句可点进片段详情定位。
final class _ClipHitCard extends ConsumerStatefulWidget {
  const _ClipHitCard({required this.clip, required this.query});

  final _ClipHits clip;
  final String query;

  @override
  ConsumerState<_ClipHitCard> createState() => _ClipHitCardState();
}

final class _ClipHitCardState extends ConsumerState<_ClipHitCard> {
  bool _expanded = false;

  /// 预览的命中句数（原型 hit-preview：先看 2 句）。
  static const _previewCount = 2;

  void _openSegment(BuildContext context, int? positionMs) {
    var uri = '/segment/${Uri.encodeComponent(widget.clip.recording.id)}';
    if (positionMs != null) {
      uri = '$uri?t=$positionMs';
    }
    context.push(uri);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final recording = widget.clip.recording;
    final hits = widget.clip.entries;
    final transcript = ref.watch(transcriptProvider(recording.id)).value;
    final speakers = transcript?.utterances
        .map((u) => u.speaker)
        .whereType<int>()
        .toSet()
        .length;
    final title =
        recording.title ?? transcript?.utterances.firstOrNull?.text ?? hits.first.hit.utterance.text;
    final amber = Theme.of(context).brightness == Brightness.dark
        ? EchoColors.recording
        : EchoColors.recordingInk;
    final shown = _expanded ? hits : hits.take(_previewCount);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 头部：标题 + 元信息；点击进片段详情（不定位到具体句）。
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
              onTap: () => _openSegment(context, null),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            speakers == null
                                ? formatDuration(recording.duration)
                                : '${l10n.speakerCount(speakers)} · ${formatDuration(recording.duration)}',
                            style: text.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    // 「N 处命中」：琥珀数字（tabular figures）。
                    Text(
                      l10n.searchHitCount(hits.length),
                      style: text.labelSmall?.copyWith(
                        color: amber,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // 命中句行：等宽时间戳 + 高亮句（发丝线分隔），点击定位到该句。
          for (final (index, entry) in shown.indexed)
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () =>
                    _openSegment(context, entry.hit.utterance.start.inMilliseconds),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(color: scheme.outlineVariant),
                      bottom: index == shown.length - 1 && hits.length <= _previewCount
                          ? BorderSide(color: scheme.outlineVariant)
                          : BorderSide.none,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: Text(
                          formatClock(recording.startedAt.add(entry.hit.utterance.start)),
                          style: text.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontFamily: EchoFonts.mono,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _HighlightedText(text: entry.hit.utterance.text, query: widget.query),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          // 命中句多于预览数：展开全部 / 收起。
          if (hits.length > _previewCount)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 2, 8, 4),
              child: TextButton(
                onPressed: () => setState(() => _expanded = !_expanded),
                child: Text(
                  _expanded ? l10n.searchCollapseHits : l10n.searchExpandHits(hits.length),
                  style: text.labelMedium?.copyWith(color: amber),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 把命中的词加粗高亮（不区分大小写）。
final class _HighlightedText extends StatelessWidget {
  const _HighlightedText({required this.text, required this.query});

  final String text;
  final String query;

  @override
  Widget build(BuildContext context) {
    final lowerText = text.toLowerCase();
    final lowerQuery = query.toLowerCase();
    final spans = <TextSpan>[];
    var start = 0;
    while (true) {
      final index = lowerText.indexOf(lowerQuery, start);
      if (index < 0) {
        spans.add(TextSpan(text: text.substring(start)));
        break;
      }
      if (index > start) {
        spans.add(TextSpan(text: text.substring(start, index)));
      }
      spans.add(
        TextSpan(
          text: text.substring(index, index + query.length),
          style: TextStyle(
            color: Theme.of(context).colorScheme.primary,
            fontWeight: FontWeight.bold,
          ),
        ),
      );
      start = index + query.length;
    }
    return RichText(
      text: TextSpan(style: DefaultTextStyle.of(context).style, children: spans),
    );
  }
}
