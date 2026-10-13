/// 片段处理状态徽标：待处理 / 已降噪 / 已转写 / 失败。
/// 文字徽标为主，已转写才带一点主色底。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../theme/theme.dart';

/// 显示 [ProcessingStatus] 的小圆角徽标。
final class StatusBadge extends StatelessWidget {
  const StatusBadge({required this.status, super.key});

  final ProcessingStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    // 中性徽标：surface 底 + 细描边，不用 surfaceContainerHighest 的紫灰 tint；
    // 已转写仍用主色底做「完成」信号，失败用红。
    final (String label, Color bg, Color fg, Color? border) = switch (status) {
      ProcessingStatus.recorded => (
        l10n.statusRecorded,
        scheme.surface,
        scheme.onSurfaceVariant,
        scheme.outlineVariant,
      ),
      ProcessingStatus.denoised => (
        l10n.statusDenoised,
        scheme.surface,
        scheme.onSurfaceVariant,
        scheme.outlineVariant,
      ),
      ProcessingStatus.completed => (
        l10n.statusTranscribed,
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
        null,
      ),
      ProcessingStatus.failed => (
        l10n.statusFailed,
        EchoColors.error.withValues(alpha: 0.12),
        EchoColors.error,
        null,
      ),
    };
    return Semantics(
      label: label,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
          border: border == null ? null : Border.all(color: border),
        ),
        child: Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: fg)),
      ),
    );
  }
}
