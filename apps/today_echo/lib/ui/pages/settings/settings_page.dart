/// 设置页：录音、总结时间、术语表、大模型（API key 走 SecretStore）、飞书、存储、
/// 模型下载、语言与隐私说明。所有修改立即调用 SettingsRepository.save。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../l10n/app_localizations.dart';
import '../../../platform/android/battery_optimization.dart';
import '../../providers/providers.dart';
import '../../widgets/format.dart';

/// 设置页。
final class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsAsync = ref.watch(settingsProvider);
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tabSettings)),
      body: settingsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('${l10n.loadFailed}: $error')),
        data: (settings) => Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: _SettingsForm(settings: settings),
          ),
        ),
      ),
    );
  }
}

final class _SettingsForm extends ConsumerStatefulWidget {
  const _SettingsForm({required this.settings});

  final AppSettings settings;

  @override
  ConsumerState<_SettingsForm> createState() => _SettingsFormState();
}

final class _SettingsFormState extends ConsumerState<_SettingsForm> {
  Future<void> _save(AppSettings Function(AppSettings) update) async {
    final settings = update(widget.settings);
    await ref.read(settingsRepositoryProvider).save(settings);
  }

  Future<void> _writeSecret(String key, String? value) async {
    await ref.read(secretStoreProvider).write(key, value);
  }

  ScaffoldMessengerState? _messenger;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _messenger = ScaffoldMessenger.maybeOf(context);
  }

  /// 保存成功提示（不跨 async gap 使用 BuildContext）。
  void _showSaved() {
    final messenger = _messenger;
    if (messenger == null) {
      return;
    }
    final l10n = AppLocalizations.of(context)!;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.settingsSaved)));
  }

  Future<void> _saveAndNotify(AppSettings Function(AppSettings) update) async {
    await _save(update);
    if (mounted) {
      _showSaved();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settings = widget.settings;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(l10n.sectionRecording, style: Theme.of(context).textTheme.titleMedium),
        Card(
          child: Column(
            children: [
              ListTile(
                key: const Key('silence-timeout'),
                title: Text(l10n.silenceTimeout),
                subtitle: Slider(
                  value: settings.silenceTimeoutMinutes.clamp(1, 30).toDouble(),
                  min: 1,
                  max: 30,
                  divisions: 29,
                  label: l10n.minutes(settings.silenceTimeoutMinutes),
                  onChanged: (v) =>
                      _save((s) => s.copyWith(silenceTimeoutMinutes: v.round())).then((_) {
                        if (mounted) _showSaved();
                      }),
                ),
                trailing: Text(l10n.minutes(settings.silenceTimeoutMinutes)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(l10n.sectionSummary, style: Theme.of(context).textTheme.titleMedium),
        Card(
          child: ListTile(
            key: const Key('summary-time'),
            title: Text(l10n.summaryTime),
            trailing: Text(
              formatClock(DateTime(2026, 1, 1, settings.summaryHour, settings.summaryMinute)),
            ),
            onTap: () async {
              final picked = await showTimePicker(
                context: context,
                initialTime: TimeOfDay(hour: settings.summaryHour, minute: settings.summaryMinute),
              );
              if (picked != null) {
                await _save(
                  (s) => s.copyWith(summaryHour: picked.hour, summaryMinute: picked.minute),
                );
                if (context.mounted) {
                  _showSaved();
                }
              }
            },
          ),
        ),
        const SizedBox(height: 16),
        _GlossarySection(
          settings: settings,
          onAdd: (term) => _save((s) => s.copyWith(glossary: [...s.glossary, term])),
          onDelete: (term) =>
              _save((s) => s.copyWith(glossary: s.glossary.where((t) => t != term).toList())),
        ),
        const SizedBox(height: 16),
        Text(l10n.sectionLlm, style: Theme.of(context).textTheme.titleMedium),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _TextField(
                  textFieldKey: const Key('llm-base-url'),
                  label: l10n.llmBaseUrl,
                  initialValue: settings.llmBaseUrl,
                  onSubmit: (v) => _save((s) => s.copyWith(llmBaseUrl: v.trim())),
                ),
                const SizedBox(height: 12),
                _TextField(
                  textFieldKey: const Key('llm-model'),
                  label: l10n.llmModel,
                  initialValue: settings.llmModel,
                  onSubmit: (v) => _save((s) => s.copyWith(llmModel: v.trim())),
                ),
                const SizedBox(height: 12),
                _TextField(
                  textFieldKey: const Key('llm-api-key'),
                  label: l10n.llmApiKey,
                  initialValue: null,
                  obscureText: true,
                  onSubmit: (v) async {
                    await _writeSecret(SecretKeys.llmApiKey, v.isEmpty ? null : v);
                    if (context.mounted) {
                      _showSaved();
                    }
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(l10n.sectionFeishu, style: Theme.of(context).textTheme.titleMedium),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                SwitchListTile(
                  key: const Key('feishu-enabled'),
                  title: Text(l10n.feishuEnabled),
                  contentPadding: EdgeInsets.zero,
                  value: settings.feishuEnabled,
                  onChanged: (v) => _saveAndNotify((s) => s.copyWith(feishuEnabled: v)),
                ),
                _TextField(
                  textFieldKey: const Key('feishu-app-id'),
                  label: l10n.feishuAppId,
                  initialValue: settings.feishuAppId,
                  onSubmit: (v) => _save((s) => s.copyWith(feishuAppId: v.trim())),
                ),
                const SizedBox(height: 12),
                _TextField(
                  textFieldKey: const Key('feishu-receive-id'),
                  label: l10n.feishuReceiveId,
                  initialValue: settings.feishuReceiveId,
                  onSubmit: (v) => _save((s) => s.copyWith(feishuReceiveId: v.trim())),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: const Key('feishu-receive-id-type'),
                  initialValue: settings.feishuReceiveIdType,
                  decoration: InputDecoration(labelText: l10n.feishuReceiveIdType),
                  items: const [
                    DropdownMenuItem(value: 'open_id', child: Text('open_id')),
                    DropdownMenuItem(value: 'user_id', child: Text('user_id')),
                    DropdownMenuItem(value: 'chat_id', child: Text('chat_id')),
                    DropdownMenuItem(value: 'email', child: Text('email')),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      _save((s) => s.copyWith(feishuReceiveIdType: v)).then((_) {
                        if (mounted) _showSaved();
                      });
                    }
                  },
                ),
                const SizedBox(height: 12),
                _TextField(
                  textFieldKey: const Key('feishu-app-secret'),
                  label: l10n.feishuAppSecret,
                  initialValue: null,
                  obscureText: true,
                  onSubmit: (v) async {
                    await _writeSecret(SecretKeys.feishuAppSecret, v.isEmpty ? null : v);
                    if (context.mounted) {
                      _showSaved();
                    }
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(l10n.sectionStorage, style: Theme.of(context).textTheme.titleMedium),
        Card(
          child: Column(
            children: [
              ListTile(
                key: const Key('keep-original-days'),
                title: Text(l10n.keepOriginalDays),
                trailing: Text('${settings.rawRetentionDays}'),
                subtitle: Slider(
                  value: settings.rawRetentionDays.clamp(1, 365).toDouble(),
                  min: 1,
                  max: 365,
                  onChanged: (v) => _save((s) => s.copyWith(rawRetentionDays: v.round())),
                ),
              ),
              ListTile(
                key: const Key('keep-denoised-days'),
                title: Text(l10n.keepDenoisedDays),
                trailing: Text('${settings.denoisedRetentionDays}'),
                subtitle: Slider(
                  value: settings.denoisedRetentionDays.clamp(1, 365).toDouble(),
                  min: 1,
                  max: 365,
                  onChanged: (v) => _save((s) => s.copyWith(denoisedRetentionDays: v.round())),
                ),
              ),
              ListTile(
                key: const Key('min-free-space'),
                title: Text(l10n.minFreeSpace),
                trailing: Text('${settings.minFreeSpaceMb}'),
                subtitle: Slider(
                  value: settings.minFreeSpaceMb.clamp(128, 8192).toDouble(),
                  min: 128,
                  max: 8192,
                  onChanged: (v) => _save((s) => s.copyWith(minFreeSpaceMb: v.round())),
                ),
              ),
              SwitchListTile(
                key: const Key('charge-only'),
                title: Text(l10n.chargeOnly),
                value: settings.processOnlyWhenCharging,
                onChanged: (v) => _saveAndNotify((s) => s.copyWith(processOnlyWhenCharging: v)),
              ),
              SwitchListTile(
                key: const Key('launch-at-startup'),
                title: Text(l10n.launchAtStartup),
                value: settings.launchAtStartup,
                onChanged: (v) => _saveAndNotify((s) => s.copyWith(launchAtStartup: v)),
              ),
              // 国产 ROM 保活入口：只提供入口与说明，不强制。
              if (defaultTargetPlatform == TargetPlatform.android)
                ListTile(
                  key: const Key('ignore-battery-optimization'),
                  title: Text(l10n.ignoreBatteryOptimization),
                  trailing: const Icon(LucideIcons.chevronRight),
                  onTap: () => requestIgnoreBatteryOptimization(),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(l10n.sectionModel, style: Theme.of(context).textTheme.titleMedium),
        _ModelSection(),
        const SizedBox(height: 16),
        Text(l10n.sectionLanguage, style: Theme.of(context).textTheme.titleMedium),
        Card(
          child: SwitchListTile(
            key: const Key('follow-system-locale'),
            title: Text(l10n.followSystemLocale),
            value: settings.followSystemLocale,
            onChanged: (v) => _saveAndNotify((s) => s.copyWith(followSystemLocale: v)),
          ),
        ),
        const SizedBox(height: 16),
        Text(l10n.sectionPrivacy, style: Theme.of(context).textTheme.titleMedium),
        Card(
          child: ListTile(leading: const Icon(LucideIcons.check), title: Text(l10n.privacyNote)),
        ),
        const SizedBox(height: 32),
      ],
    );
  }
}

/// 术语表：chip 增删。
final class _GlossarySection extends StatelessWidget {
  const _GlossarySection({required this.settings, required this.onAdd, required this.onDelete});

  final AppSettings settings;
  final Future<void> Function(String term) onAdd;
  final Future<void> Function(String term) onDelete;

  Future<void> _showAddDialog(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final controller = TextEditingController();
    final term = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.addTerm),
        content: TextField(
          key: const Key('glossary-input'),
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(hintText: l10n.glossaryHint),
          onSubmitted: (v) => Navigator.of(dialogContext).pop(v.trim()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: Text(l10n.cancel)),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text.trim()),
            child: Text(l10n.ok),
          ),
        ],
      ),
    );
    if (term != null && term.isNotEmpty) {
      await onAdd(term);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(l10n.sectionGlossary, style: Theme.of(context).textTheme.titleMedium),
            ),
            TextButton.icon(
              key: const Key('add-term'),
              onPressed: () => _showAddDialog(context),
              icon: const Icon(LucideIcons.plus, size: 18),
              label: Text(l10n.addTerm),
            ),
          ],
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: settings.glossary.isEmpty
                ? Text(l10n.glossaryHint, style: Theme.of(context).textTheme.bodySmall)
                : Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final term in settings.glossary)
                        InputChip(
                          label: Text(term),
                          onDeleted: () => onDelete(term),
                          deleteButtonTooltipMessage: l10n.delete,
                        ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}

/// 模型区：就绪状态 + 下载进度。
final class _ModelSection extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final readyAsync = ref.watch(modelReadyProvider);
    final downloadAsync = ref.watch(modelDownloadProvider);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: readyAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Text('${l10n.loadFailed}: $error'),
          data: (ready) {
            final downloading = downloadAsync.value;
            return Row(
              children: [
                Icon(
                  ready ? LucideIcons.check : LucideIcons.download,
                  color: ready ? Theme.of(context).colorScheme.primary : null,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    downloading == null
                        ? (ready ? l10n.modelReady : l10n.modelMissing)
                        : l10n.downloadingModel(downloading.kind.name),
                  ),
                ),
                if (!ready && downloading == null)
                  FilledButton(
                    key: const Key('download-models'),
                    onPressed: () => ref.invalidate(modelDownloadProvider),
                    child: Text(l10n.downloadModels),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// 带标签的文本输入行：失焦或回车时提交。
/// [textFieldKey] 转给内部 TextField（key 不放在包装组件上，便于测试 finder 唯一命中）。
final class _TextField extends StatefulWidget {
  const _TextField({
    required this.label,
    required this.onSubmit,
    this.initialValue,
    this.obscureText = false,
    this.textFieldKey,
  });

  final String label;
  final String? initialValue;
  final bool obscureText;
  final Key? textFieldKey;
  final Future<void> Function(String value) onSubmit;

  @override
  State<_TextField> createState() => _TextFieldState();
}

final class _TextFieldState extends State<_TextField> {
  late final TextEditingController _controller = TextEditingController(text: widget.initialValue);
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus && _controller.text != (widget.initialValue ?? '')) {
        widget.onSubmit(_controller.text);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      key: widget.textFieldKey,
      controller: _controller,
      focusNode: _focus,
      obscureText: widget.obscureText,
      decoration: InputDecoration(labelText: widget.label),
      onSubmitted: (v) => widget.onSubmit(v),
    );
  }
}
