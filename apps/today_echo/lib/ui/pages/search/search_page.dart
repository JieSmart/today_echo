/// 搜索页：搜索框 → 文字稿全文检索（300ms 防抖），命中词高亮，点击进入片段详情并定位。
/// 宽屏（≥ 840）左固定搜索栏、右结果列表；窄屏上下排。
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers/providers.dart';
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
        return ListView.builder(
          padding: const EdgeInsets.only(bottom: 16),
          itemCount: entries.length,
          itemBuilder: (context, index) {
            final entry = entries[index];
            final shownAt = entry.displayedAt;
            return _ResultRow(
              text: entry.hit.utterance.text,
              query: query,
              shownAt: shownAt,
              onTap: () {
                final positionMs = entry.hit.utterance.start.inMilliseconds;
                context.push(
                  '/segment/${Uri.encodeComponent(entry.hit.recordingId)}?t=$positionMs',
                );
              },
            );
          },
        );
      },
    );
  }
}

/// 搜索结果行：行式列表 + 发丝分隔线，不用卡片。
final class _ResultRow extends StatelessWidget {
  const _ResultRow({
    required this.text,
    required this.query,
    required this.shownAt,
    required this.onTap,
  });

  final String text;
  final String query;
  final DateTime? shownAt;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _HighlightedText(text: text, query: query),
              if (shownAt != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    formatClock(shownAt!),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
            ],
          ),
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
