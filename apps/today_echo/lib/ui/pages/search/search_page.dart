/// 搜索页：搜索框 → 文字稿全文检索（300ms 防抖），命中词琥珀高亮；
/// 空态给「试一试」建议 chips（点击填入搜索）；结果对齐原型 screens-search.jsx：
/// 按天分组，组内按片段聚合卡片（片段标题 + 时长/说话人 + 命中句预览 +
/// 展开全部 + 「N 处命中」），点击命中句进片段详情并定位（?t=positionMs）。
/// 单列版式（内容 max-width ~720 居中），与今天页同构。
///
/// 结果不再一刀切截断：按 [searchPageSize] 一页增量「加载更多」；
/// 「包含最近删除」开关（默认关）控制是否检索最近删除的片段。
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
import '../../widgets/split_row.dart';

/// 搜索防抖时长。
const searchDebounce = Duration(milliseconds: 300);

/// 搜索每页条数：一页不满即无更多结果（BACKLOG A2-6）。
const searchPageSize = 50;

/// 搜索页。
final class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

final class _SearchPageState extends ConsumerState<SearchPage> {
  Timer? _debounce;
  String _query = '';

  /// 是否把「最近删除」的片段也纳入检索（默认关，BACKLOG A2-8）。
  bool _includeTrashed = false;
  final TextEditingController _fieldController = TextEditingController();

  @override
  void dispose() {
    _debounce?.cancel();
    _fieldController.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(searchDebounce, () {
      if (mounted) {
        setState(() => _query = value.trim());
      }
    });
  }

  /// 建议 chip 点击：直接填入并立即检索（不走防抖）。
  void _applySuggestion(String term) {
    _debounce?.cancel();
    _fieldController.text = term;
    setState(() => _query = term);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final palette = context.echo;

    // 一体化胶囊搜索框（原型 .searchbox）：大圆角、描边、聚焦 accent 描边、
    // 前置搜索图标，无浮动 label。
    final field = TextField(
      key: const Key('search-field'),
      controller: _fieldController,
      style: Theme.of(context).textTheme.bodyMedium,
      decoration: InputDecoration(
        hintText: l10n.searchHint,
        prefixIcon: const Icon(Icons.search, semanticLabel: 'search', size: 18),
        prefixIconColor: scheme.onSurfaceVariant,
        isDense: true,
        filled: true,
        fillColor: palette.isDark ? palette.bg : palette.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.isDark ? palette.line : scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.isDark ? palette.line : scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.accent),
        ),
      ),
      onChanged: _onChanged,
    );

    final Widget results;
    if (_query.isEmpty) {
      // 空态：试一试建议 chips（原型 .sugg）。
      results = Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Wrap(
          key: const Key('search-suggestions'),
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            Text(
              l10n.searchTryLabel,
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
            for (final term in l10n.searchSuggestions.split(RegExp('[、,]')))
              _SuggestionChip(label: term, onTap: () => _applySuggestion(term)),
          ],
        ),
      );
    } else {
      results = _SearchResults(query: _query, includeTrashed: _includeTrashed);
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tabSearch)),
      body: SafeArea(
        child: PageFrame(
          maxWidth: 720,
          child: PagePadding(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                field,
                // 「包含最近删除」开关：找刚删的内容时打开，默认不打扰。
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: SplitRow(
                    leading: Text(
                      l10n.searchIncludeTrashed,
                      style: Theme.of(context).textTheme.labelMedium
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                    trailing: Switch(
                      key: const Key('search-include-trashed'),
                      value: _includeTrashed,
                      onChanged: (value) => setState(() => _includeTrashed = value),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(child: results),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 「试一试」建议 chip（原型 .sugg .fchip）：描边圆角胶囊，点击填入搜索。
final class _SuggestionChip extends StatelessWidget {
  const _SuggestionChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
      ),
    );
  }
}

/// 检索结果区：自己管分页状态（查询词 / 「包含最近删除」变化时整体重拉），
/// 按页经 [searchPageSize] 增量拉取，底部给「加载更多 / 没有更多结果」。
final class _SearchResults extends ConsumerStatefulWidget {
  const _SearchResults({required this.query, required this.includeTrashed});

  final String query;

  /// 是否包含「最近删除」的片段。
  final bool includeTrashed;

  @override
  ConsumerState<_SearchResults> createState() => _SearchResultsState();
}

final class _SearchResultsState extends ConsumerState<_SearchResults> {
  final _entries = <SearchEntry>[];

  /// 上一页拉满 [searchPageSize] 条即认为可能还有下一页。
  bool _hasMore = true;
  bool _loading = false;
  Object? _error;

  /// 递增请求序号：查询词 / 开关快速变化时丢弃过期响应。
  int _requestSeq = 0;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void didUpdateWidget(covariant _SearchResults oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query || oldWidget.includeTrashed != widget.includeTrashed) {
      _reload();
    }
  }

  /// 查询条件变化：清空已加载页，从第一页重拉。
  void _reload() {
    final seq = ++_requestSeq;
    setState(() {
      _entries.clear();
      _hasMore = true;
      _error = null;
      _loading = true;
    });
    _fetchPage(seq);
  }

  void _loadMore() {
    setState(() => _loading = true);
    _fetchPage(_requestSeq);
  }

  Future<void> _fetchPage(int seq) async {
    try {
      final hits = await ref
          .read(transcriptRepositoryProvider)
          .search(
            widget.query,
            limit: searchPageSize,
            offset: _entries.length,
            includeTrashed: widget.includeTrashed,
          );
      final recordingRepo = ref.read(recordingRepositoryProvider);
      final entries = <SearchEntry>[];
      for (final hit in hits) {
        entries.add(SearchEntry(hit: hit, recording: await recordingRepo.byId(hit.recordingId)));
      }
      if (!mounted || seq != _requestSeq) {
        return;
      }
      setState(() {
        _entries.addAll(entries);
        _hasMore = hits.length == searchPageSize;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted || seq != _requestSeq) {
        return;
      }
      // 已有内容时保留列表，底部的「加载更多」仍可重试。
      setState(() {
        _loading = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (_entries.isEmpty) {
      if (_loading) {
        return const Center(child: CircularProgressIndicator());
      }
      if (_error != null) {
        return Center(child: Text('${l10n.loadFailed}: $_error'));
      }
      return Center(child: Text(l10n.searchEmpty));
    }
    return _GroupedResults(
      entries: _entries,
      query: widget.query,
      footer: _ResultListFooter(
        hasMore: _hasMore,
        loading: _loading,
        error: _error,
        onLoadMore: _loadMore,
      ),
    );
  }
}

/// 结果列表底部分页脚：还有下一页给描边「加载更多」（加载中转圈），
/// 拉完给「没有更多结果」；翻页失败保留按钮可重试。
final class _ResultListFooter extends StatelessWidget {
  const _ResultListFooter({
    required this.hasMore,
    required this.loading,
    required this.error,
    required this.onLoadMore,
  });

  final bool hasMore;
  final bool loading;
  final Object? error;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    if (!hasMore) {
      return Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 8),
        child: Center(
          child: Text(
            l10n.searchNoMore,
            style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: Column(
        children: [
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                '${l10n.loadFailed}: $error',
                style: text.labelSmall?.copyWith(color: scheme.error),
              ),
            ),
          OutlinedButton(
            key: const Key('search-load-more'),
            onPressed: loading ? null : onLoadMore,
            child: loading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(l10n.searchLoadMore),
          ),
        ],
      ),
    );
  }
}

/// 一个片段的全部命中：同一 recordingId 的命中句聚在一起。
final class _ClipHits {
  const _ClipHits({required this.recording, required this.entries});

  final Recording recording;
  final List<SearchEntry> entries;
}

/// 按天分组的结果列表：天组头（10月13日 · 星期一）→ 片段卡片 → 分页脚。
final class _GroupedResults extends StatelessWidget {
  const _GroupedResults({required this.entries, required this.query, this.footer});

  final List<SearchEntry> entries;
  final String query;

  /// 列表底部的分页脚（加载更多 / 没有更多结果）。
  final Widget? footer;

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
        ?footer,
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
    final speakers = transcript?.utterances.map((u) => u.speaker).whereType<int>().toSet().length;
    final title =
        recording.title ??
        transcript?.utterances.firstOrNull?.text ??
        hits.first.hit.utterance.text;
    final amber = context.echo.accentOnSurface;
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
                            // 片段标题用衬线（与今天页 ClipCard 统一）。
                            style: text.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w500,
                              fontFamily: EchoFonts.serif,
                              fontFamilyFallback: EchoFonts.serifFallback,
                            ),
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
                onTap: () => _openSegment(context, entry.hit.utterance.start.inMilliseconds),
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
                        child: _HighlightedText(
                          text: entry.hit.utterance.text,
                          query: widget.query,
                        ),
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
    // 命中高亮（原型 mark）：accent 淡底 + accent 字加粗，不再用主色纯字。
    final palette = context.echo;
    final highlightStyle = TextStyle(
      color: palette.accentOnSurface,
      fontWeight: FontWeight.bold,
      backgroundColor: palette.accent.withValues(alpha: palette.isDark ? 0.28 : 0.18),
    );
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
      spans.add(TextSpan(text: text.substring(index, index + query.length), style: highlightStyle));
      start = index + query.length;
    }
    return RichText(
      text: TextSpan(style: DefaultTextStyle.of(context).style, children: spans),
    );
  }
}
