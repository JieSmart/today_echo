/// 设置「日志」分组：等级、控制台、崩溃 AI 解释、最近日志与日志目录。
///
/// 自包含 ConsumerWidget：等级/开关走 `loggingSettingsProvider`，即时生效并
/// 落盘；最近日志读本进程 Talker 历史（主 isolate）。
library;

import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart' as icons;
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../../l10n/app_localizations.dart';
import '../../providers/logging_settings_provider.dart';
import 'settings_widgets.dart';

Widget buildLoggingSection(BuildContext context, {required bool showSectionTitle}) {
  return _LoggingSection(showSectionTitle: showSectionTitle);
}

final class _LoggingSection extends ConsumerWidget {
  const _LoggingSection({required this.showSectionTitle});

  final bool showSectionTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final settings = ref.watch(loggingSettingsProvider);
    final controller = ref.read(loggingSettingsProvider.notifier);
    final service = ref.watch(loggingSettingsServiceProvider);
    final caption = prism.AppTextStyle.caption1
        .of(context)
        .copyWith(color: prism.ColorScheme.of(context).onSurfaceVariant);

    return SettingsSection(
      title: l10n.sectionLogging,
      showTitle: showSectionTitle,
      desc: l10n.loggingDesc,
      children: [
        SettingsRow(
          title: l10n.logLevelTitle,
          desc: l10n.logLevelDesc,
          trailing: _LogLevelDropdown(value: settings.level, onChanged: controller.setLevel),
        ),
        SettingsRow(
          title: l10n.logConsoleTitle,
          desc: l10n.logConsoleDesc,
          trailing: prism.Switch(
            key: const Key('log-console-switch'),
            value: settings.console,
            semanticLabel: l10n.logConsoleTitle,
            onChanged: controller.setConsole,
          ),
        ),
        SettingsRow(
          title: l10n.logAiExplainTitle,
          desc: l10n.logAiExplainDesc,
          trailing: prism.Switch(
            key: const Key('log-ai-explain-switch'),
            value: settings.aiExplain,
            semanticLabel: l10n.logAiExplainTitle,
            onChanged: controller.setAiExplain,
          ),
        ),
        SettingsRow(
          key: const Key('log-recent-row'),
          title: l10n.logRecentTitle,
          desc: l10n.logRecentDesc,
          trailing: Text(
            '${EchoLog.recentLines(maxLines: 1000).length} ${l10n.logRecentCountUnit}',
            style: caption,
          ),
          onTap: () => _showLogViewer(context, l10n),
        ),
        SettingsRow(
          key: const Key('log-open-dir-row'),
          title: l10n.logOpenDirTitle,
          desc: service.logsDir.path,
          isLast: true,
          onTap: () => _openLogsDir(context, service.logsDir.path, l10n),
        ),
      ],
    );
  }

  Future<void> _showLogViewer(BuildContext context, AppLocalizations l10n) async {
    final lines = EchoLog.recentLines(maxLines: 1000);
    EchoLog.debug('界面', '打开日志查看器（${lines.length} 条）');
    final text = lines.isEmpty ? l10n.logViewerEmpty : lines.join('\n');
    await prism.showFloatingDialog<void>(
      context: context,
      child: prism.AlertDialog(
        title: l10n.logViewerTitle,
        actions: [
          prism.TextButton(
            key: const Key('log-copy-all'),
            onPressed: () {
              EchoLog.info('界面', '复制全部日志（${lines.length} 条）');
              Clipboard.setData(ClipboardData(text: text));
            },
            child: Text(l10n.logCopyAll),
          ),
          prism.FilledButton(
            key: const Key('log-viewer-close'),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.ok),
          ),
        ],
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900, maxHeight: 460),
          child: SingleChildScrollView(
            child: Text(
              text,
              style: prism.AppTextStyle.caption1
                  .of(context)
                  .copyWith(
                    fontFamily: 'Menlo',
                    fontFamilyFallback: const ['SF Mono', 'monospace'],
                  ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openLogsDir(BuildContext context, String path, AppLocalizations l10n) async {
    EchoLog.debug('界面', '打开日志目录（${Platform.isMacOS ? 'Finder' : '复制路径'}）');
    if (Platform.isMacOS) {
      await Process.run('open', [path]);
      return;
    }
    await Clipboard.setData(ClipboardData(text: path));
    if (context.mounted) {
      prism.BannerHost.maybeOf(context)?.show(l10n.logPathCopied);
    }
  }
}

/// 日志等级下拉（PopupAnchor + PopupMenu，与飞书接收目标/文字大小同款）。
final class _LogLevelDropdown extends StatelessWidget {
  const _LogLevelDropdown({required this.value, required this.onChanged});

  final EchoLogLevel value;
  final ValueChanged<EchoLogLevel> onChanged;

  List<({EchoLogLevel level, String label})> _options(AppLocalizations l10n) => [
    (level: EchoLogLevel.verbose, label: l10n.logLevelVerbose),
    (level: EchoLogLevel.debug, label: l10n.logLevelDebug),
    (level: EchoLogLevel.info, label: l10n.logLevelInfo),
    (level: EchoLogLevel.warning, label: l10n.logLevelWarning),
    (level: EchoLogLevel.error, label: l10n.logLevelError),
    (level: EchoLogLevel.off, label: l10n.logLevelOff),
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final options = _options(l10n);
    final current = options.firstWhere((o) => o.level == value);
    final scheme = prism.ColorScheme.of(context);
    return prism.PopupAnchor(
      targetBuilder: (open) => DropdownAnchor(
        key: const Key('log-level-anchor'),
        onTap: open,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                current.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: prism.AppTextStyle.footnote.of(context).copyWith(color: scheme.onSurface),
              ),
            ),
            const SizedBox(width: 6),
            icons.GlyphIcon(icons.Glyphs.caretDown, size: 14, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
      popupBuilder: (_) => prism.PopupMenu(
        items: [
          for (final option in options)
            prism.PopupMenuItem(
              label: option.label,
              checked: option.level == value,
              onPressed: () => onChanged(option.level),
            ),
        ],
      ),
    );
  }
}
