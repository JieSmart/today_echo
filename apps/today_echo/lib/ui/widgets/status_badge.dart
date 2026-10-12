/// 片段处理状态徽标：待处理 / 已降噪 / 已转写 / 失败。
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
    final (String label, Color bg, Color fg) = switch (status) {
      ProcessingStatus.recorded => (
        l10n.statusRecorded,
        scheme.surfaceContainerHighest,
        scheme.onSurface,
      ),
      ProcessingStatus.denoised => (
        l10n.statusDenoised,
        scheme.secondaryContainer,
        scheme.onSecondaryContainer,
      ),
      ProcessingStatus.transcribed => (
        l10n.statusTranscribed,
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
      ),
      ProcessingStatus.failed => (
        l10n.statusFailed,
        EchoColors.error.withValues(alpha: 0.15),
        EchoColors.error,
      ),
    };
    return Semantics(
      label: label,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: fg)),
      ),
    );
  }
}
