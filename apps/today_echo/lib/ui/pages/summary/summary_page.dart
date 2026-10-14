/// 总结页：某天的 Markdown 总结 + 重新生成 / 飞书链接 / 空态「立即生成」。
/// 正文阅读区限制行宽；宽屏左操作栏 + 右正文。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gpt_markdown/gpt_markdown.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers/providers.dart';
import '../../widgets/page_layout.dart';
import '../today/date_switcher.dart';
import 'summary_day_header.dart';

/// 总结页。
final class SummaryPage extends ConsumerStatefulWidget {
  const SummaryPage({super.key});

  @override
  ConsumerState<SummaryPage> createState() => _SummaryPageState();
}

final class _SummaryPageState extends ConsumerState<SummaryPage> {
  bool _generating = false;
  String? _generateError;

  Future<void> _generate(DateTime day) async {
    setState(() {
      _generating = true;
      _generateError = null;
    });
    try {
      await ref.read(summaryControllerProvider).generateNow(day);
    } catch (error) {
      if (mounted) {
        setState(() => _generateError = error.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _generating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final day = ref.watch(selectedDayProvider);
    final summaryAsync = ref.watch(summaryOfDayProvider(day));
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tabSummary)),
      body: SafeArea(
        child: PageFrame(
          child: PagePadding(
            child: ListView(
              children: [
                SummaryDayHeader(day: day),
                DateSwitcher(day: day),
                const SizedBox(height: 12),
                summaryAsync.when(
                  loading: () => const Center(
                    child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()),
                  ),
                  error: (error, _) => Center(child: Text('${l10n.loadFailed}: $error')),
                  data: (summary) => _SummaryBody(
                    summary: summary,
                    generating: _generating,
                    generateError: _generateError,
                    onGenerate: () => _generate(day),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

final class _SummaryBody extends StatelessWidget {
  const _SummaryBody({
    required this.summary,
    required this.generating,
    required this.generateError,
    required this.onGenerate,
  });

  final DailySummary? summary;
  final bool generating;
  final String? generateError;
  final VoidCallback onGenerate;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;

    if (generating) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Center(
          child: Column(
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 12),
              Text(l10n.generating),
            ],
          ),
        ),
      );
    }

    if (summary == null || summary!.markdown.isEmpty) {
      return Column(
        children: [
          if (generateError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                l10n.generateFailed(generateError!),
                style: TextStyle(color: scheme.error),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Column(
              children: [
                Icon(LucideIcons.fileText, size: 40, color: scheme.outline),
                const SizedBox(height: 12),
                Text(l10n.emptySummaryTitle, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  l10n.emptySummaryHint,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  key: const Key('generate-now'),
                  onPressed: onGenerate,
                  icon: const Icon(LucideIcons.refreshCw, size: 18),
                  label: Text(l10n.generateNow),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (generateError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(l10n.generateFailed(generateError!), style: TextStyle(color: scheme.error)),
          ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              key: const Key('regenerate'),
              onPressed: onGenerate,
              icon: const Icon(LucideIcons.refreshCw, size: 18),
              label: Text(l10n.regenerate),
            ),
            if (summary!.feishuUrl != null)
              OutlinedButton.icon(
                key: const Key('feishu-link'),
                onPressed: () => _showFeishuLink(context, summary!.feishuUrl!),
                icon: const Icon(LucideIcons.link, size: 18),
                label: Text(l10n.openFeishu),
              ),
          ],
        ),
        const SizedBox(height: 8),
        // 阅读行宽：Markdown 正文限制在舒适区间，宽屏不全宽拉满。
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: SizedBox(
              width: double.infinity,
              // gpt_markdown：LLM 输出容错 + 任务清单/引用块内置支持。
              child: GptMarkdown(
                key: const Key('summary-markdown'),
                summary!.markdown,
                style: Theme.of(context).textTheme.bodyMedium!,
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _showFeishuLink(BuildContext context, String url) {
    final l10n = AppLocalizations.of(context)!;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.summaryLinkTitle),
        content: SelectableText(url),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: url));
              if (dialogContext.mounted) {
                ScaffoldMessenger.of(dialogContext)
                    .showSnackBar(SnackBar(content: Text(l10n.copied)));
              }
            },
            child: Text(l10n.copyLink),
          ),
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: Text(l10n.close)),
        ],
      ),
    );
  }
}
