/// 搜索页：搜索框 → 文字稿全文检索（300ms 防抖），命中词蓝高亮；
/// 空态给「试一试」建议 chips（点击填入搜索）；结果对齐原型 screens-search.jsx：
/// 按天分组，组内按片段聚合卡片（片段标题 + 时长/说话人 + 命中句预览 +
/// 展开全部 + 「N 处命中」），点击命中句进片段详情并定位（构造参数直传，
/// ?t= 已随 URL 路由退役）。
/// 单列版式（内容 max-width ~720 居中），与今天页同构。
///
/// 结果不再一刀切截断：按 [searchPageSize] 一页增量「加载更多」；
/// 「包含最近删除」开关（默认关）控制是否检索最近删除的片段。
///
/// 环 8 起全 Prism：搜索输入 = `prism.SearchField`（UI.md §4.4，清除按钮
/// 本地化来自 UiLocalizations.clearSearch）；「包含最近删除」行 =
/// `prism.ListRow` 插槽 + `prism.Switch`（semanticLabel 必填，旧 SplitRow
/// 消费点退役，BACKLOG）；结果卡 = `prism.Card(inert: true)` + `ListRow`
/// 行（UI.md §4.2/§4.3，命中句行可点定位）；空态 = `prism.NullStatus` +
/// `Illustration.search`（UI.md §4.3）；分页脚 = `prism.OutlinedButton` +
/// `ActivityIndicator`；蓝语义色走页面显式 Ink 档（UI.md §2.2a/§3.1）。
/// 命中高亮、按天分组、翻页逻辑不动，只换皮。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../../l10n/app_localizations.dart';
import '../../providers/providers.dart';
import '../../theme/theme.dart';
import '../../widgets/format.dart';
import '../../widgets/page_layout.dart';
import '../segment/segment_detail_page.dart';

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
  void initState() {
    super.initState();
    EchoLog.debug('页面', '进入「搜索」页');
  }

  @override
  void dispose() {
    EchoLog.debug('页面', '离开「搜索」页');
    _debounce?.cancel();
    _fieldController.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(searchDebounce, () {
      if (mounted) {
        final query = value.trim();
        // 不打印查询词正文，只记长度与是否为空。
        EchoLog.debug('界面', '搜索页应用查询（${query.isEmpty ? '空' : '${query.length} 字'}）');
        setState(() => _query = query);
      }
    });
  }

  /// 建议 chip 点击：直接填入并立即检索（不走防抖）。
  void _applySuggestion(String term) {
    EchoLog.info('界面', '搜索页点击建议词（${term.length} 字）');
    _debounce?.cancel();
    _fieldController.text = term;
    setState(() => _query = term);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);

    // 一体化胶囊搜索框（原型 .searchbox）：Prism SearchField 自带搜索
    // glyph、聚焦描边与清除按钮（UiLocalizations.clearSearch）。
    final field = prism.SearchField(
      key: const Key('search-field'),
      controller: _fieldController,
      hintText: l10n.searchHint,
      fill: scheme.surfaceContainerLow,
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
              style: prism.AppTextStyle.caption1
                  .of(context)
                  .copyWith(color: scheme.onSurfaceVariant),
            ),
            for (final term in l10n.searchSuggestions.split(RegExp('[、,]')))
              prism.Chip(label: term, onPressed: () => _applySuggestion(term)),
          ],
        ),
      );
    } else {
      results = _SearchResults(query: _query, includeTrashed: _includeTrashed);
    }

    return SafeArea(
      child: PageFrame(
        maxWidth: 720,
        child: PagePadding(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 页面标题（原型 .screen-head h2）：衬线页面级显式样式（UI.md
              // §2.3）。桌面（侧栏可见）不渲染——侧栏已标明当前页，标题只属
              // 窄屏（C6）。
              if (prism.ViewScope.isMobileOf(context)) ...[
                Text(
                  l10n.tabSearch,
                  style: TextStyle(
                    fontFamily: EchoFonts.serif,
                    fontFamilyFallback: EchoFonts.serifFallback,
                    fontSize: 22,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
              ],
              field,
              // 「包含最近删除」开关：找刚删的内容时打开，默认不打扰。
              // ListRow 插槽左右分置（旧 SplitRow 消费点退役，UI.md §4.2）。
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: prism.ListRow(
                  title: Text(
                    l10n.searchIncludeTrashed,
                    style: prism.AppTextStyle.caption1
                        .of(context)
                        .copyWith(color: scheme.onSurfaceVariant),
                  ),
                  trailing: prism.Switch(
                    key: const Key('search-include-trashed'),
                    value: _includeTrashed,
                    // semanticLabel 必填（UI.md §4.4，读屏）。
                    semanticLabel: l10n.searchIncludeTrashed,
                    onChanged: (value) {
                      EchoLog.info('界面', '搜索页「包含最近删除」${value ? '开启' : '关闭'}');
                      setState(() => _includeTrashed = value);
                    },
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(child: results),
            ],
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
    EchoLog.debug('界面', '搜索页重拉第 1 页（包含最近删除=${widget.includeTrashed}，查询${widget.query.length} 字）');
    setState(() {
      _entries.clear();
      _hasMore = true;
      _error = null;
      _loading = true;
    });
    _fetchPage(seq);
  }

  void _loadMore() {
    EchoLog.debug('界面', '搜索页加载更多（offset=${_entries.length}）');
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
        EchoLog.debug('界面', '搜索页丢弃过期响应（seq=$seq/$_requestSeq）');
        return;
      }
      EchoLog.debug('界面', '搜索页第 ${_entries.length ~/ searchPageSize + 1} 页返回 ${hits.length} 命中');
      if (hits.isEmpty) {
        EchoLog.debug('界面', '搜索页无命中（空态展示）');
      }
      setState(() {
        _entries.addAll(entries);
        _hasMore = hits.length == searchPageSize;
        _loading = false;
        _error = null;
      });
    } catch (error, stackTrace) {
      if (!mounted || seq != _requestSeq) {
        return;
      }
      EchoLog.error('页面', '搜索页检索失败（offset=${_entries.length}）', error, stackTrace);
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
    final scheme = prism.ColorScheme.of(context);
    if (_entries.isEmpty) {
      if (_loading) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: prism.ActivityIndicator(size: 24, semanticLabel: l10n.loading),
          ),
        );
      }
      if (_error != null) {
        return Center(
          child: Text(
            '${l10n.loadFailed}: $_error',
            style: prism.AppTextStyle.body.of(context).copyWith(color: scheme.error),
          ),
        );
      }
      // 无结果空态（UI.md §4.3：NullStatus + Illustration）。
      return prism.NullStatus(illustration: prism.Illustration.search, label: l10n.searchEmpty);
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
    final scheme = prism.ColorScheme.of(context);
    if (!hasMore) {
      return Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 8),
        child: Center(
          child: Text(
            l10n.searchNoMore,
            style: prism.AppTextStyle.caption2.of(context).copyWith(color: scheme.onSurfaceVariant),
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
                style: prism.AppTextStyle.caption2.of(context).copyWith(color: scheme.error),
              ),
            ),
          prism.OutlinedButton(
            key: const Key('search-load-more'),
            onPressed: loading ? null : onLoadMore,
            child: loading
                ? prism.ActivityIndicator(size: 16, semanticLabel: l10n.loading)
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
    final scheme = prism.ColorScheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 4),
      child: Semantics(
        header: true,
        child: Text(
          formatDate(day, locale: Localizations.localeOf(context).toString()),
          style: prism.AppTextStyle.subheadline
              .of(context)
              .copyWith(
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
/// 卡片 = `prism.Card(inert: true)`（纯展示卡，onPressed 省略会灰化内容
/// 文字——inert 保持启用配色；按压由卡内行各自应答）。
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

  /// 进片段详情定位：`?t=` 参数已随 URL 路由退役，改为构造参数直传
  /// （TECH §2.2.3；clip_card / 本页已有 positionMs 值）。
  void _openSegment(BuildContext context, int? positionMs) {
    EchoLog.info(
      '界面',
      '搜索页打开片段详情（${echoShortId(widget.clip.recording.id)}，${positionMs == null ? '不定位' : '定位 ${positionMs}ms'}）',
    );
    Navigator.of(context).push(
      prism.CardPageRoute<void>(
        builder: (_) => SegmentDetailPage(
          recordingId: widget.clip.recording.id,
          initialSeek: Duration(milliseconds: positionMs ?? 0),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    final dark = prism.Theme.brightnessOf(context) == Brightness.dark;
    final recording = widget.clip.recording;
    final hits = widget.clip.entries;
    final transcript = ref.watch(transcriptProvider(recording.id)).value;
    final speakers = transcript?.utterances.map((u) => u.speaker).whereType<int>().toSet().length;
    final title =
        recording.title ??
        transcript?.utterances.firstOrNull?.text ??
        hits.first.hit.utterance.text;
    // 蓝语义文本：亮色暖纸底用 Ink 档保对比度（UI.md §3.1 recordingInk）。
    final accent = dark ? EchoColors.recording : EchoColors.recordingInk;
    final shown = _expanded ? hits : hits.take(_previewCount);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: prism.Card(
        inert: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 头部行：标题 + 元信息 + 「N 处命中」；点击进片段详情
            // （不定位到具体句）。PressRegion 行内按压（UI.md §4.2）。
            prism.PressRegion(
              onTap: () => _openSegment(context, null),
              shape: prism.AppShape.top(prism.AppCorner.md),
              overlay: prism.PressRegion.pressOverlay,
              child: prism.ListRow(
                title: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      // 片段标题用衬线（与今天页 ClipCard 统一）。
                      style: prism.AppTextStyle.body
                          .of(context, emphasized: true)
                          .copyWith(
                            fontFamily: EchoFonts.serif,
                            fontFamilyFallback: EchoFonts.serifFallback,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      speakers == null
                          ? formatDuration(recording.duration)
                          : '${l10n.speakerCount(speakers)} · ${formatDuration(recording.duration)}',
                      style: prism.AppTextStyle.caption2
                          .of(context)
                          .copyWith(
                            color: scheme.onSurfaceVariant,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                    ),
                  ],
                ),
                trailing: Text(
                  l10n.searchHitCount(hits.length),
                  style: prism.AppTextStyle.caption2
                      .of(context)
                      .copyWith(
                        color: accent,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
              ),
            ),
            // 命中句行：等宽时间戳 + 高亮句（发丝线分隔），点击定位到该句。
            for (final (index, entry) in shown.indexed) ...[
              if (index > 0) const prism.Divider(height: 1, thickness: 1),
              prism.PressRegion(
                onTap: () => _openSegment(context, entry.hit.utterance.start.inMilliseconds),
                shape: prism.AppShape.all(prism.AppCorner.none),
                overlay: prism.PressRegion.pressOverlay,
                child: prism.ListRow(
                  leading: Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Text(
                      formatClock(recording.startedAt.add(entry.hit.utterance.start)),
                      style: prism.AppTextStyle.caption2
                          .of(context)
                          .copyWith(
                            color: scheme.onSurfaceVariant,
                            fontFamily: EchoFonts.mono,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                    ),
                  ),
                  title: _HighlightedText(text: entry.hit.utterance.text, query: widget.query),
                ),
              ),
            ],
            // 命中句多于预览数：展开全部 / 收起。
            if (hits.length > _previewCount)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 2, 8, 4),
                child: prism.TextButton(
                  onPressed: () {
                    EchoLog.debug('界面', '搜索页${_expanded ? '收起' : '展开'}全部命中句');
                    setState(() => _expanded = !_expanded);
                  },
                  child: Text(
                    _expanded ? l10n.searchCollapseHits : l10n.searchExpandHits(hits.length),
                    style: prism.AppTextStyle.caption2.of(context).copyWith(color: accent),
                  ),
                ),
              ),
          ],
        ),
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
    final scheme = prism.ColorScheme.of(context);
    final dark = prism.Theme.brightnessOf(context) == Brightness.dark;
    final lowerText = text.toLowerCase();
    final lowerQuery = query.toLowerCase();
    // 命中高亮（原型 mark）：蓝淡底 + 蓝字加粗（UI.md §2.2a 页面显式
    // Ink 档：亮色 recordingInk / 暗色 recording）。
    final highlightStyle = TextStyle(
      color: dark ? EchoColors.recording : EchoColors.recordingInk,
      fontWeight: FontWeight.bold,
      backgroundColor: EchoColors.recording.withValues(alpha: dark ? 0.28 : 0.18),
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
      text: TextSpan(
        // 命中句正文显式 body + onSurface：卡片 inert 的 DefaultTextStyle
        // 是 onSurfaceVariant，正文不应随行元数据一起灰化。
        style: prism.AppTextStyle.body.of(context).copyWith(color: scheme.onSurface),
        children: spans,
      ),
    );
  }
}
