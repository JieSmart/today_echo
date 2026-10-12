/// 搜索页：搜索框 → 文字稿全文检索（300ms 防抖），命中词高亮，点击进入片段详情并定位。
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers/providers.dart';
import '../../widgets/format.dart';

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

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tabSearch)),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: TextField(
                  key: const Key('search-field'),
                  decoration: InputDecoration(
                    hintText: l10n.searchHint,
                    prefixIcon: const Icon(Icons.search, semanticLabel: 'search'),
                    border: const OutlineInputBorder(),
                  ),
                  onChanged: _onChanged,
                ),
              ),
              Expanded(
                child: _query.isEmpty
                    ? Center(child: Text(l10n.searchTooShort))
                    : _SearchResults(query: _query),
              ),
            ],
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
            return Card(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: ListTile(
                title: _HighlightedText(text: entry.hit.utterance.text, query: query),
                subtitle: shownAt == null ? null : Text(formatClock(shownAt)),
                onTap: () {
                  final positionMs = entry.hit.utterance.start.inMilliseconds;
                  context.push(
                    '/segment/${Uri.encodeComponent(entry.hit.recordingId)}?t=$positionMs',
                  );
                },
              ),
            );
          },
        );
      },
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
