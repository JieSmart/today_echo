/// 设置分组的可寻址构建函数：设置弹窗（桌面）与 Android 全屏设置页共用
/// 同一批分组构建逻辑，保证两条入口看到的内容一致。
///
/// 每个分组吃 [AppSettings] 与回调（写回由调用方负责——全屏页走
/// SettingsRepository.save，弹窗同一套），返回「组外标题 + 描边块」的
/// [SettingsSection]。分组清单见 [SettingsGroupId]。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../l10n/app_localizations.dart';
import '../../../platform/android/battery_optimization.dart';
import '../../models/model_setup_controller.dart';
import '../../models/model_setup_format.dart';
import '../../widgets/privacy_flow.dart';
import 'llm_providers_section.dart';
import 'settings_widgets.dart';
import 'storage_path_row.dart';

/// 设置分组标识：弹窗左列与全屏页装配共用。
enum SettingsGroupId {
  recording,
  summary,
  glossary,
  llm,
  asrRemote,
  feishu,
  storage,
  model,
  appearance,
  language,
  privacy,
}

/// 设置修改的统一动作：更新设置表单并保存（调用方决定是否提示「已保存」）。
typedef SettingsSaver = Future<void> Function(AppSettings Function(AppSettings) update);

/// 保存飞书 App Secret 的动作：经 LlmConfigRepository 写 llm.json 根字段
/// `feishuAppSecret`（与 DynamicSummaryPublisher 的读取口径同源——v5 迁移后
/// 密钥只住 llm.json，不再写 SecretStore，否则设置页改动永远不生效）。
typedef FeishuSecretSaver = Future<void> Function(String value);

/// 「本机语音模型」入口动作：全屏页 push '/models'；桌面弹窗先关弹窗再
/// push（避免弹窗压住子页）。
typedef OpenModelsPage = void Function();

/// 构建一个设置分组；[groupId] 寻址，弹窗右栏与全屏页共用。
Widget buildSettingsSection(
  BuildContext context, {
  required WidgetRef ref,
  required AppSettings settings,
  required SettingsGroupId groupId,
  required SettingsSaver onSave,
  required FeishuSecretSaver onSaveFeishuSecret,
  required OpenModelsPage onOpenModels,
  Future<void> Function()? onReplayOnboarding,
}) {
  final l10n = AppLocalizations.of(context)!;
  switch (groupId) {
    case SettingsGroupId.recording:
      return _recordingSection(context, settings, onSave);
    case SettingsGroupId.summary:
      return _summarySection(l10n);
    case SettingsGroupId.glossary:
      return _glossarySection(context, settings, onSave);
    case SettingsGroupId.llm:
      return _llmEntrySection(context, ref, onOpenModels);
    case SettingsGroupId.asrRemote:
      return _asrSection(context, settings, onSave);
    case SettingsGroupId.feishu:
      return _feishuSection(context, settings, onSave, onSaveFeishuSecret);
    case SettingsGroupId.storage:
      return _storageSection(context, settings, onSave);
    case SettingsGroupId.model:
      return _modelSection(context, ref, onOpenModels);
    case SettingsGroupId.appearance:
      return _appearanceSection(context, settings, onSave);
    case SettingsGroupId.language:
      return _languageSection(settings, onSave);
    case SettingsGroupId.privacy:
      return _privacySection(context, ref, onReplayOnboarding);
  }
}

Widget _recordingSection(BuildContext context, AppSettings settings, SettingsSaver onSave) {
  return Builder(
    builder: (context) {
      final l10n = AppLocalizations.of(context)!;
      return SettingsSection(
        title: l10n.sectionRecording,
        children: [
          SettingsRow(
            key: const Key('silence-timeout'),
            title: l10n.silenceTimeout,
            trailing: EchoStepper(
              value: settings.silenceTimeoutMinutes.clamp(1, 30),
              step: 1,
              min: 1,
              max: 30,
              format: l10n.minutes,
              minusKey: const Key('silence-timeout-minus'),
              plusKey: const Key('silence-timeout-plus'),
              onChanged: (v) => onSave((s) => s.copyWith(silenceTimeoutMinutes: v)),
            ),
          ),
        ],
      );
    },
  );
}

Widget _summarySection(AppLocalizations l10n) => SettingsSection(
  title: l10n.sectionSummary,
  children: [
    // 总结只在用户点击时发生（隐私红线）。原来这里的「总结时间 + 每日自动
    // 生成」已删除：它会未经点击就把当天文字发给大模型，与产品承诺冲突。
    SettingsRow(
      key: const Key('summary-on-click'),
      title: l10n.summaryOnClickTitle,
      desc: l10n.summaryOnClickDesc,
      isLast: true,
    ),
  ],
);

Widget _glossarySection(BuildContext context, AppSettings settings, SettingsSaver onSave) {
  return Builder(
    builder: (context) {
      return GlossarySection(
        settings: settings,
        onAdd: (term) => onSave((s) => s.copyWith(glossary: [...s.glossary, term])),
        onDelete: (term) =>
            onSave((s) => s.copyWith(glossary: s.glossary.where((t) => t != term).toList())),
      );
    },
  );
}

/// 大模型接口分组：供应商域配置的管理入口（详情在 LlmProvidersSection）。
Widget _llmEntrySection(BuildContext context, WidgetRef ref, OpenModelsPage onOpenModels) {
  return Builder(builder: (context) => LlmProvidersSection(onOpenModels: onOpenModels));
}

Widget _asrSection(BuildContext context, AppSettings settings, SettingsSaver onSave) {
  return Builder(
    builder: (context) {
      final l10n = AppLocalizations.of(context)!;
      return SettingsSection(
        title: l10n.sectionAsrRemote,
        children: [
          SettingsRow(
            title: l10n.asrRemoteEnabled,
            desc: l10n.asrRemoteDesc,
            trailing: EchoSwitch(
              switchKey: const Key('asr-remote-enabled'),
              value: settings.asrRemoteEnabled,
              onChanged: (v) => onSave((s) => s.copyWith(asrRemoteEnabled: v)),
            ),
          ),
          // 实时字幕档位：本地（本机模型，默认） / 远程（流式上传自部署服务）。
          SettingsRow(
            key: const Key('live-asr-source'),
            title: l10n.liveAsrSource,
            desc: l10n.liveAsrSourceDesc,
            trailing: EchoSegmented(
              segmentKey: const ValueKey('live-asr-segmented'),
              children: [
                SegmentedOption(
                  key: const Key('live-asr-local'),
                  label: l10n.liveAsrLocal,
                  selected: settings.liveAsrSource != 'remote',
                  showDivider: true,
                  onTap: () => onSave((s) => s.copyWith(liveAsrSource: 'local')),
                ),
                SegmentedOption(
                  key: const Key('live-asr-remote'),
                  label: l10n.liveAsrRemote,
                  selected: settings.liveAsrSource == 'remote',
                  showDivider: false,
                  onTap: () => onSave((s) => s.copyWith(liveAsrSource: 'remote')),
                ),
              ],
            ),
          ),
          SettingsRow(
            isLast: true,
            title: l10n.asrBaseUrl,
            desc: l10n.asrBaseUrlDesc,
            trailing: InlineTextField(
              textFieldKey: const Key('asr-base-url'),
              label: l10n.asrBaseUrl,
              initialValue: settings.asrBaseUrl,
              onSubmit: (v) => onSave((s) => s.copyWith(asrBaseUrl: v.trim())),
            ),
          ),
        ],
      );
    },
  );
}

Widget _feishuSection(
  BuildContext context,
  AppSettings settings,
  SettingsSaver onSave,
  FeishuSecretSaver onSaveFeishuSecret,
) {
  return Builder(
    builder: (context) {
      final l10n = AppLocalizations.of(context)!;
      return SettingsSection(
        title: l10n.sectionFeishu,
        children: [
          SettingsRow(
            title: l10n.feishuEnabled,
            trailing: EchoSwitch(
              switchKey: const Key('feishu-enabled'),
              value: settings.feishuEnabled,
              onChanged: (v) => onSave((s) => s.copyWith(feishuEnabled: v)),
            ),
          ),
          SettingsRow(
            title: l10n.feishuAppId,
            trailing: InlineTextField(
              textFieldKey: const Key('feishu-app-id'),
              label: l10n.feishuAppId,
              initialValue: settings.feishuAppId,
              onSubmit: (v) => onSave((s) => s.copyWith(feishuAppId: v.trim())),
            ),
          ),
          SettingsRow(
            title: l10n.feishuReceiveId,
            trailing: InlineTextField(
              textFieldKey: const Key('feishu-receive-id'),
              label: l10n.feishuReceiveId,
              initialValue: settings.feishuReceiveId,
              onSubmit: (v) => onSave((s) => s.copyWith(feishuReceiveId: v.trim())),
            ),
          ),
          SettingsRow(
            title: l10n.feishuReceiveIdType,
            // ConstrainedBox 而非固定宽：文字放大时输入行内部内容按需变宽，
            // 不产生 RenderFlex 溢出；常规字号下按 240 上限撑满。
            trailing: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 240),
              child: SizedBox(
                width: double.infinity,
                child: DropdownButtonFormField<String>(
                  key: const Key('feishu-receive-id-type'),
                  initialValue: settings.feishuReceiveIdType,
                  style: Theme.of(context).textTheme.labelMedium
                      ?.copyWith(color: Theme.of(context).colorScheme.onSurface),
                  decoration: const InputDecoration(
                    isDense: true,
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'open_id', child: Text('open_id')),
                    DropdownMenuItem(value: 'user_id', child: Text('user_id')),
                    DropdownMenuItem(value: 'chat_id', child: Text('chat_id')),
                    DropdownMenuItem(value: 'email', child: Text('email')),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      onSave((s) => s.copyWith(feishuReceiveIdType: v));
                    }
                  },
                ),
              ),
            ),
          ),
          SettingsRow(
            isLast: true,
            title: l10n.feishuAppSecret,
            trailing: InlineTextField(
              textFieldKey: const Key('feishu-app-secret'),
              label: l10n.feishuAppSecret,
              initialValue: null,
              obscureText: true,
              onSubmit: (v) => onSaveFeishuSecret(v.trim()),
            ),
          ),
        ],
      );
    },
  );
}

Widget _storageSection(BuildContext context, AppSettings settings, SettingsSaver onSave) {
  return Builder(
    builder: (context) {
      final l10n = AppLocalizations.of(context)!;
      return SettingsSection(
        title: l10n.sectionStorage,
        children: [
          // 数据存储路径：仅 macOS（Android 存储由系统管，不提供更改入口）。
          if (defaultTargetPlatform == TargetPlatform.macOS) const StoragePathRow(),
          SettingsRow(
            key: const Key('keep-original-days'),
            title: l10n.keepOriginalDays,
            trailing: EchoStepper(
              value: settings.rawRetentionDays.clamp(7, 365),
              step: 15,
              min: 7,
              max: 365,
              format: l10n.trashDaysUnit,
              minusKey: const Key('keep-original-days-minus'),
              plusKey: const Key('keep-original-days-plus'),
              onChanged: (v) => onSave((s) => s.copyWith(rawRetentionDays: v)),
            ),
          ),
          SettingsRow(
            key: const Key('keep-denoised-days'),
            title: l10n.keepDenoisedDays,
            trailing: EchoStepper(
              value: settings.denoisedRetentionDays.clamp(7, 365),
              step: 15,
              min: 7,
              max: 365,
              format: l10n.trashDaysUnit,
              minusKey: const Key('keep-denoised-days-minus'),
              plusKey: const Key('keep-denoised-days-plus'),
              onChanged: (v) => onSave((s) => s.copyWith(denoisedRetentionDays: v)),
            ),
          ),
          // 最近删除保留（原型 Stepper：1–90 天，步进 5）。
          SettingsRow(
            key: const Key('trash-retention'),
            title: l10n.keepTrashDays,
            trailing: EchoStepper(
              value: settings.trashRetentionDays.clamp(1, 90),
              step: 5,
              min: 1,
              max: 90,
              format: l10n.trashDaysUnit,
              minusKey: const Key('trash-retention-minus'),
              plusKey: const Key('trash-retention-plus'),
              onChanged: (v) => onSave((s) => s.copyWith(trashRetentionDays: v)),
            ),
          ),
          // 磁盘阈值：改 Stepper（原型同形态），步进 256 MB。
          SettingsRow(
            key: const Key('min-free-space'),
            title: l10n.minFreeSpace,
            trailing: EchoStepper(
              value: settings.minFreeSpaceMb.clamp(128, 8192),
              step: 256,
              min: 128,
              max: 8192,
              format: l10n.unitMB,
              minusKey: const Key('min-free-space-minus'),
              plusKey: const Key('min-free-space-plus'),
              onChanged: (v) => onSave((s) => s.copyWith(minFreeSpaceMb: v)),
            ),
          ),
          SettingsRow(
            title: l10n.chargeOnly,
            trailing: EchoSwitch(
              switchKey: const Key('charge-only'),
              value: settings.processOnlyWhenCharging,
              onChanged: (v) => onSave((s) => s.copyWith(processOnlyWhenCharging: v)),
            ),
          ),
          // 当晚无录音提醒（21:30 一次，本地通知）：默认开，可关。
          SettingsRow(
            title: l10n.streakReminder,
            desc: l10n.streakReminderDesc,
            trailing: EchoSwitch(
              switchKey: const Key('streak-reminder'),
              value: settings.streakReminderEnabled,
              onChanged: (v) => onSave((s) => s.copyWith(streakReminderEnabled: v)),
            ),
          ),
          SettingsRow(
            isLast: defaultTargetPlatform != TargetPlatform.android,
            title: l10n.launchAtStartup,
            trailing: EchoSwitch(
              switchKey: const Key('launch-at-startup'),
              value: settings.launchAtStartup,
              onChanged: (v) => onSave((s) => s.copyWith(launchAtStartup: v)),
            ),
          ),
          // 国产 ROM 保活入口：只提供入口与说明，不强制。
          if (defaultTargetPlatform == TargetPlatform.android)
            SettingsRow(
              isLast: true,
              key: const Key('ignore-battery-optimization'),
              title: l10n.ignoreBatteryOptimization,
              onTap: () => requestIgnoreBatteryOptimization(),
              trailing: Icon(
                LucideIcons.chevronRight,
                size: 16,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      );
    },
  );
}

Widget _modelSection(BuildContext context, WidgetRef ref, OpenModelsPage onOpenModels) {
  return Builder(
    builder: (context) {
      final l10n = AppLocalizations.of(context)!;
      final setup = ref.watch(modelSetupProvider);
      final installed = setup.installed;
      final downloading = setup.phase == SetupPhase.downloading;
      final subtitle = downloading
          ? '${l10n.ringDownloading} ${((setup.snapshot?.fraction ?? 0) * 100).floor()}%'
          : installed == null
          ? l10n.modelsNone
          : l10n.modelsCurrent(tierLabel(installed, l10n));
      return SettingsSection(
        title: l10n.sectionModel,
        children: [
          ListTile(
            key: const Key('open-models'),
            leading: Icon(
              installed == null ? LucideIcons.download : LucideIcons.audioWaveform,
              color: installed == null ? null : Theme.of(context).colorScheme.primary,
            ),
            title: Text(l10n.modelsTitle),
            subtitle: Text(subtitle),
            trailing: const Icon(LucideIcons.chevronRight),
            onTap: onOpenModels,
          ),
        ],
      );
    },
  );
}

Widget _appearanceSection(BuildContext context, AppSettings settings, SettingsSaver onSave) {
  return Builder(
    builder: (context) {
      final l10n = AppLocalizations.of(context)!;
      // 外观：主色调变体（原型 Tweaks 面板「主色调」两档）。
      // 亮暗仍跟随系统——这里只换强调色与结构色的冷暖。
      return SettingsSection(
        title: l10n.sectionAppearance,
        children: [
          SettingsRow(
            isLast: true,
            key: const Key('theme-variant'),
            title: l10n.themeVariant,
            desc: l10n.themeVariantDesc,
            trailing: EchoSegmented(
              children: [
                for (final variant in AppThemeVariant.values)
                  SegmentedOption(
                    key: Key('theme-${variant.name}'),
                    label: variant == AppThemeVariant.lamp ? l10n.themeLamp : l10n.themeMoon,
                    selected: variant == settings.themeVariant,
                    showDivider: variant != AppThemeVariant.values.last,
                    onTap: () => onSave((s) => s.copyWith(themeVariant: variant)),
                  ),
              ],
            ),
          ),
        ],
      );
    },
  );
}

Widget _languageSection(AppSettings settings, SettingsSaver onSave) {
  return Builder(
    builder: (context) {
      final l10n = AppLocalizations.of(context)!;
      return SettingsSection(
        title: l10n.sectionLanguage,
        children: [
          SettingsRow(
            isLast: true,
            title: l10n.followSystemLocale,
            trailing: EchoSwitch(
              switchKey: const Key('follow-system-locale'),
              value: settings.followSystemLocale,
              onChanged: (v) => onSave((s) => s.copyWith(followSystemLocale: v)),
            ),
          ),
        ],
      );
    },
  );
}

Widget _privacySection(
  BuildContext context,
  WidgetRef ref,
  Future<void> Function()? onReplayOnboarding,
) {
  return Builder(
    builder: (context) {
      final l10n = AppLocalizations.of(context)!;
      return SettingsSection(
        title: l10n.sectionPrivacyFull,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PrivacyFlowWidget(),
                const SizedBox(height: 12),
                // 原型：隐私卡底部一行——重看引导按钮 + 判定同样只发文字。
                Wrap(
                  spacing: 14,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      key: const Key('replay-onboarding'),
                      onPressed: onReplayOnboarding,
                      icon: const Icon(LucideIcons.history, size: 14),
                      label: Text(l10n.privacyReplayOnboarding),
                    ),
                    Text(
                      l10n.privacyJudgementNote,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      );
    },
  );
}

/// 术语表：chip 增删（分组头带「添加术语」按钮，与其他组头不同形）。
final class GlossarySection extends StatelessWidget {
  const GlossarySection({
    super.key,
    required this.settings,
    required this.onAdd,
    required this.onDelete,
  });

  final AppSettings settings;
  final Future<void> Function(String term) onAdd;
  final Future<void> Function(String term) onDelete;

  Future<void> _showAddDialog(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final term = await showEchoInputDialog(
      context,
      title: l10n.addTerm,
      hint: l10n.glossaryHint,
      inputKey: const Key('glossary-input'),
    );
    if (term != null && term.isNotEmpty) {
      await onAdd(term);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 24, bottom: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.sectionGlossary,
                  style: text.labelLarge?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.08,
                  ),
                ),
              ),
              TextButton.icon(
                key: const Key('add-term'),
                onPressed: () => _showAddDialog(context),
                icon: const Icon(LucideIcons.plus, size: 18),
                label: Text(l10n.addTerm),
              ),
            ],
          ),
        ),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
          ),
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
