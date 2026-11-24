/// 片段处理状态徽标：待处理 / 已降噪 / 已转写 / 失败。
/// 文字徽标为主，已转写才带一点主色底。
///
/// 环 5 起内部改由 Prism Chip 系实现（UI.md §4.8）：中性态 = MetaChip，
/// 语义态 = TonalChip 显式传色（转写完成 = primaryContainer 族、失败 =
/// dangerInk 族）；对外 API 不变，页面零改动。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../l10n/app_localizations.dart';
import '../theme/theme.dart';

/// 显示 [ProcessingStatus] 的小圆角徽标。
final class StatusBadge extends StatelessWidget {
  const StatusBadge({required this.status, super.key});

  final ProcessingStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    final dark = prism.Theme.brightnessOf(context) == Brightness.dark;
    return switch (status) {
      // 中性态：MetaChip（抬高表面、caption 字号、单行省略）。
      ProcessingStatus.recorded => prism.MetaChip(label: l10n.statusRecorded),
      ProcessingStatus.denoised => prism.MetaChip(label: l10n.statusDenoised),
      // 完成 = primaryContainer 族（琥珀语义：主动完成）。
      ProcessingStatus.completed => prism.TonalChip(
        label: l10n.statusTranscribed,
        color: scheme.primaryContainer,
        foregroundColor: scheme.onPrimaryContainer,
      ),
      // 失败 = dangerInk 族显式色（§2.2a，不走 error 库红）。
      ProcessingStatus.failed => prism.TonalChip(
        label: l10n.statusFailed,
        color: EchoColors.danger.withValues(alpha: 0.15),
        foregroundColor: dark ? EchoColors.danger : EchoColors.dangerInk,
      ),
    };
  }
}
