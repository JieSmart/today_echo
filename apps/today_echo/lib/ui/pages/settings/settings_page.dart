/// 设置页：录音、总结说明（只在点击时生成的隐私承诺）、术语表、大模型（API key
/// 走 SecretStore）、飞书、存储、模型下载、语言与隐私说明。所有修改立即调用
/// SettingsRepository.save。
/// 版式对齐原型 screens-settings.jsx：小节头（组外）+ 描边块（radius 16），
/// 块内是行式条目——左 label（w500）+ 说明小字，右值/控件；行间发丝线。
/// 数值统一用 Stepper（− 值 +，mono 数字），开关用琥珀 on 态主题化 Switch。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../l10n/app_localizations.dart';
import '../../../platform/android/battery_optimization.dart';
import '../../models/model_setup_controller.dart';
import '../../models/model_setup_format.dart';
import '../../providers/providers.dart';
import '../../theme/theme.dart';
import '../../widgets/page_layout.dart';
import '../../widgets/privacy_flow.dart';
import '../../widgets/split_row.dart';
import 'storage_path_row.dart';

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
        data: (settings) => SafeArea(
          child: PageFrame(
            child: PagePadding(child: _SettingsForm(settings: settings)),
          ),
        ),
      ),
    );
  }
}

/// 一个设置分组：小节头（标题 + 可选说明，组外）+ 细描边块（radius 16）。
final class _SettingsSection extends StatelessWidget {
  const _SettingsSection({required this.title, this.desc, required this.children});

  final String title;
  final String? desc;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 24, bottom: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: text.labelLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.08,
                ),
              ),
              if (desc != null) ...[
                const SizedBox(height: 2),
                Text(desc!, style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
              ],
            ],
          ),
        ),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Column(children: children),
        ),
      ],
    );
  }
}

/// 一个行式条目（原型 .set-row）：左 label（w500）+ 说明小字下一行，
/// 右值/控件；行间发丝线（最后一条不加）。
final class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    super.key,
    required this.title,
    this.desc,
    this.trailing,
    this.onTap,
    this.isLast = false,
  });

  final String title;
  final String? desc;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final row = Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      decoration: BoxDecoration(
        border: isLast ? null : Border(bottom: BorderSide(color: context.echo.hairline)),
      ),
      // 放得下时 label 左、trailing 贴右同一行；放不下（窄宽度 / 大字号）
      // 时 trailing 换到下一行并保持右对齐，不右溢出（SplitRow）。
      child: SplitRow(
        spacing: 14,
        runSpacing: 10,
        leading: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
            if (desc != null) ...[
              const SizedBox(height: 1),
              Text(desc!, style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
            ],
          ],
        ),
        trailing: trailing ?? const SizedBox.shrink(),
      ),
    );
    if (onTap == null) {
      return row;
    }
    return Material(
      color: Colors.transparent,
      child: InkWell(onTap: onTap, child: row),
    );
  }
}

/// 步进器（原型 .stepper）：− 值 + 胶囊，mono 数字。
final class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.value,
    required this.step,
    required this.min,
    required this.max,
    required this.format,
    required this.onChanged,
    this.minusKey,
    this.plusKey,
  });

  final int value;
  final int step;
  final int min;
  final int max;
  final String Function(int value) format;
  final ValueChanged<int> onChanged;
  final Key? minusKey;
  final Key? plusKey;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.echo;
    final borderColor = palette.isDark ? palette.line : scheme.outlineVariant;
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: borderColor),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _stepButton(
            context,
            key: minusKey,
            icon: LucideIcons.minus,
            // 允许「当前值 + 步长」不整除边界：只要不在下限之下就可用，
            // 变化量 clamp 到边界（与旧 Slider 行为一致）。
            enabled: value > min,
            onPressed: () => onChanged((value - step).clamp(min, max)),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 74),
            child: Text(
              format(value),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontFamily: EchoFonts.mono,
                fontFamilyFallback: EchoFonts.monoFallback,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          _stepButton(
            context,
            key: plusKey,
            icon: LucideIcons.plus,
            enabled: value < max,
            onPressed: () => onChanged((value + step).clamp(min, max)),
          ),
        ],
      ),
    );
  }

  Widget _stepButton(
    BuildContext context, {
    Key? key,
    required IconData icon,
    required bool enabled,
    required VoidCallback onPressed,
  }) {
    return IconButton(
      key: key,
      onPressed: enabled ? onPressed : null,
      icon: Icon(icon),
      iconSize: 14,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
  }
}

/// 主题化的行内开关：琥珀 on 态（SwitchTheme 已在 theme.dart 配好）。
final class _EchoSwitch extends StatelessWidget {
  const _EchoSwitch({required this.value, required this.onChanged, this.switchKey});

  final Key? switchKey;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Switch(key: switchKey, value: value, onChanged: onChanged);
  }
}

/// 主色调选择：分段控件（原型 .seg：描边胶囊、选中项抬起一档底色），
/// 左侧小色点预览该变体的 accent。只换主色调，不换版式。
final class _ThemeVariantPicker extends StatelessWidget {
  const _ThemeVariantPicker({required this.value, required this.onChanged});

  final AppThemeVariant value;
  final ValueChanged<AppThemeVariant> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final palette = context.echo;
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: palette.isDark ? palette.line : scheme.outlineVariant),
        borderRadius: BorderRadius.circular(10),
      ),
      clipBehavior: Clip.antiAlias,
      // 窄宽度 / textScaler 2.0 下两档并排放不下：FittedBox 整体等比收缩
      // （子级是自然宽的 Row，不会被定宽约束恒缩），保持单行分段外观不右溢出。
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final variant in AppThemeVariant.values)
              _ThemeVariantButton(
                key: Key('theme-${variant.name}'),
                label: variant == AppThemeVariant.lamp ? l10n.themeLamp : l10n.themeMoon,
                swatch: variant == AppThemeVariant.lamp
                    ? EchoColors.recording
                    : EchoColors.moonAccent,
                selected: variant == value,
                showDivider: variant != AppThemeVariant.values.last,
                onTap: () => onChanged(variant),
              ),
          ],
        ),
      ),
    );
  }
}

final class _ThemeVariantButton extends StatelessWidget {
  const _ThemeVariantButton({
    super.key,
    required this.label,
    required this.swatch,
    required this.selected,
    required this.showDivider,
    required this.onTap,
  });

  final String label;
  final Color swatch;
  final bool selected;
  final bool showDivider;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.echo;
    return Material(
      color: selected ? palette.surface : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Semantics(
          button: true,
          selected: selected,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              border: showDivider ? Border(right: BorderSide(color: palette.hairline)) : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: swatch, shape: BoxShape.circle),
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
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

/// 实时字幕档位选择：分段控件（与主色调选择同形态，原型 .seg），两档——
/// 本地识别（本机模型，默认）/ 远程识别（流式上传）。颜色是状态不是装饰，
/// 这里没有主色调选择那样的色点。
final class _LiveAsrSourcePicker extends StatelessWidget {
  const _LiveAsrSourcePicker({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final palette = context.echo;
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: palette.isDark ? palette.line : scheme.outlineVariant),
        borderRadius: BorderRadius.circular(10),
      ),
      clipBehavior: Clip.antiAlias,
      // 窄宽度 / textScaler 2.0 下两档并排放不下：FittedBox 整体等比收缩
      // （子级是自然宽的 Row，不会被定宽约束恒缩），保持单行分段外观不右溢出。
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _LiveAsrSourceButton(
              key: const Key('live-asr-local'),
              label: l10n.liveAsrLocal,
              selected: value != 'remote',
              showDivider: true,
              onTap: () => onChanged('local'),
            ),
            _LiveAsrSourceButton(
              key: const Key('live-asr-remote'),
              label: l10n.liveAsrRemote,
              selected: value == 'remote',
              showDivider: false,
              onTap: () => onChanged('remote'),
            ),
          ],
        ),
      ),
    );
  }
}

final class _LiveAsrSourceButton extends StatelessWidget {
  const _LiveAsrSourceButton({
    super.key,
    required this.label,
    required this.selected,
    required this.showDivider,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool showDivider;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.echo;
    return Material(
      color: selected ? palette.surface : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Semantics(
          button: true,
          selected: selected,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              border: showDivider ? Border(right: BorderSide(color: palette.hairline)) : null,
            ),
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 宽屏下两组并排的行：把子分组放进左右两列。
final class _SettingsColumns extends StatelessWidget {
  const _SettingsColumns({required this.left, required this.right});

  final List<Widget> left;
  final List<Widget> right;

  @override
  Widget build(BuildContext context) {
    if (!isWideContent(context)) {
      return Column(children: [...left, ...right]);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Column(children: left)),
        const SizedBox(width: 32),
        Expanded(child: Column(children: right)),
      ],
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

    final recordingGroup = _SettingsSection(
      title: l10n.sectionRecording,
      children: [
        _SettingsRow(
          key: const Key('silence-timeout'),
          title: l10n.silenceTimeout,
          trailing: _Stepper(
            value: settings.silenceTimeoutMinutes.clamp(1, 30),
            step: 1,
            min: 1,
            max: 30,
            format: l10n.minutes,
            minusKey: const Key('silence-timeout-minus'),
            plusKey: const Key('silence-timeout-plus'),
            onChanged: (v) => _save((s) => s.copyWith(silenceTimeoutMinutes: v)).then((_) {
              if (mounted) _showSaved();
            }),
          ),
        ),
      ],
    );

    final summaryGroup = _SettingsSection(
      title: l10n.sectionSummary,
      children: [
        // 总结只在用户点击时发生（隐私红线）。原来这里的「总结时间 + 每日自动
        // 生成」已删除：它会未经点击就把当天文字发给大模型，与产品承诺冲突。
        _SettingsRow(
          key: const Key('summary-on-click'),
          title: l10n.summaryOnClickTitle,
          desc: l10n.summaryOnClickDesc,
          isLast: true,
        ),
      ],
    );

    final glossaryGroup = _GlossarySection(
      settings: settings,
      onAdd: (term) => _save((s) => s.copyWith(glossary: [...s.glossary, term])),
      onDelete: (term) =>
          _save((s) => s.copyWith(glossary: s.glossary.where((t) => t != term).toList())),
    );

    final llmGroup = _SettingsSection(
      title: l10n.sectionLlm,
      desc: l10n.llmSectionDesc,
      children: [
        _SettingsRow(
          title: l10n.llmBaseUrl,
          desc: l10n.llmBaseUrlDesc,
          trailing: _InlineTextField(
            textFieldKey: const Key('llm-base-url'),
            label: l10n.llmBaseUrl,
            initialValue: settings.llmBaseUrl,
            onSubmit: (v) => _save((s) => s.copyWith(llmBaseUrl: v.trim())),
          ),
        ),
        _SettingsRow(
          title: l10n.llmModel,
          trailing: _InlineTextField(
            textFieldKey: const Key('llm-model'),
            label: l10n.llmModel,
            initialValue: settings.llmModel,
            onSubmit: (v) => _save((s) => s.copyWith(llmModel: v.trim())),
          ),
        ),
        _SettingsRow(
          isLast: true,
          title: l10n.llmApiKey,
          desc: l10n.llmApiKeyDesc,
          trailing: _InlineTextField(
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
        ),
      ],
    );

    final asrGroup = _SettingsSection(
      title: l10n.sectionAsrRemote,
      children: [
        _SettingsRow(
          title: l10n.asrRemoteEnabled,
          desc: l10n.asrRemoteDesc,
          trailing: _EchoSwitch(
            switchKey: const Key('asr-remote-enabled'),
            value: settings.asrRemoteEnabled,
            onChanged: (v) => _saveAndNotify((s) => s.copyWith(asrRemoteEnabled: v)),
          ),
        ),
        // 实时字幕档位：本地（本机模型，默认） / 远程（流式上传自部署服务）。
        _SettingsRow(
          key: const Key('live-asr-source'),
          title: l10n.liveAsrSource,
          desc: l10n.liveAsrSourceDesc,
          trailing: _LiveAsrSourcePicker(
            value: settings.liveAsrSource,
            onChanged: (v) => _saveAndNotify((s) => s.copyWith(liveAsrSource: v)),
          ),
        ),
        _SettingsRow(
          isLast: true,
          title: l10n.asrBaseUrl,
          desc: l10n.asrBaseUrlDesc,
          trailing: _InlineTextField(
            textFieldKey: const Key('asr-base-url'),
            label: l10n.asrBaseUrl,
            initialValue: settings.asrBaseUrl,
            onSubmit: (v) => _save((s) => s.copyWith(asrBaseUrl: v.trim())),
          ),
        ),
      ],
    );

    final feishuGroup = _SettingsSection(
      title: l10n.sectionFeishu,
      children: [
        _SettingsRow(
          title: l10n.feishuEnabled,
          trailing: _EchoSwitch(
            switchKey: const Key('feishu-enabled'),
            value: settings.feishuEnabled,
            onChanged: (v) => _saveAndNotify((s) => s.copyWith(feishuEnabled: v)),
          ),
        ),
        _SettingsRow(
          title: l10n.feishuAppId,
          trailing: _InlineTextField(
            textFieldKey: const Key('feishu-app-id'),
            label: l10n.feishuAppId,
            initialValue: settings.feishuAppId,
            onSubmit: (v) => _save((s) => s.copyWith(feishuAppId: v.trim())),
          ),
        ),
        _SettingsRow(
          title: l10n.feishuReceiveId,
          trailing: _InlineTextField(
            textFieldKey: const Key('feishu-receive-id'),
            label: l10n.feishuReceiveId,
            initialValue: settings.feishuReceiveId,
            onSubmit: (v) => _save((s) => s.copyWith(feishuReceiveId: v.trim())),
          ),
        ),
        _SettingsRow(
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
                    _save((s) => s.copyWith(feishuReceiveIdType: v)).then((_) {
                      if (mounted) _showSaved();
                    });
                  }
                },
              ),
            ),
          ),
        ),
        _SettingsRow(
          isLast: true,
          title: l10n.feishuAppSecret,
          trailing: _InlineTextField(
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
        ),
      ],
    );

    final storageGroup = _SettingsSection(
      title: l10n.sectionStorage,
      children: [
        // 数据存储路径：仅 macOS（Android 存储由系统管，不提供更改入口）。
        if (defaultTargetPlatform == TargetPlatform.macOS) const StoragePathRow(),
        _SettingsRow(
          key: const Key('keep-original-days'),
          title: l10n.keepOriginalDays,
          trailing: _Stepper(
            value: settings.rawRetentionDays.clamp(7, 365),
            step: 15,
            min: 7,
            max: 365,
            format: l10n.trashDaysUnit,
            minusKey: const Key('keep-original-days-minus'),
            plusKey: const Key('keep-original-days-plus'),
            onChanged: (v) => _saveAndNotify((s) => s.copyWith(rawRetentionDays: v)),
          ),
        ),
        _SettingsRow(
          key: const Key('keep-denoised-days'),
          title: l10n.keepDenoisedDays,
          trailing: _Stepper(
            value: settings.denoisedRetentionDays.clamp(7, 365),
            step: 15,
            min: 7,
            max: 365,
            format: l10n.trashDaysUnit,
            minusKey: const Key('keep-denoised-days-minus'),
            plusKey: const Key('keep-denoised-days-plus'),
            onChanged: (v) => _saveAndNotify((s) => s.copyWith(denoisedRetentionDays: v)),
          ),
        ),
        // 最近删除保留（原型 Stepper：1–90 天，步进 5）。
        _SettingsRow(
          key: const Key('trash-retention'),
          title: l10n.keepTrashDays,
          trailing: _Stepper(
            value: settings.trashRetentionDays.clamp(1, 90),
            step: 5,
            min: 1,
            max: 90,
            format: l10n.trashDaysUnit,
            minusKey: const Key('trash-retention-minus'),
            plusKey: const Key('trash-retention-plus'),
            onChanged: (v) => _saveAndNotify((s) => s.copyWith(trashRetentionDays: v)),
          ),
        ),
        // 磁盘阈值：改 Stepper（原型同形态），步进 256 MB。
        _SettingsRow(
          key: const Key('min-free-space'),
          title: l10n.minFreeSpace,
          trailing: _Stepper(
            value: settings.minFreeSpaceMb.clamp(128, 8192),
            step: 256,
            min: 128,
            max: 8192,
            format: l10n.unitMB,
            minusKey: const Key('min-free-space-minus'),
            plusKey: const Key('min-free-space-plus'),
            onChanged: (v) => _saveAndNotify((s) => s.copyWith(minFreeSpaceMb: v)),
          ),
        ),
        _SettingsRow(
          title: l10n.chargeOnly,
          trailing: _EchoSwitch(
            switchKey: const Key('charge-only'),
            value: settings.processOnlyWhenCharging,
            onChanged: (v) => _saveAndNotify((s) => s.copyWith(processOnlyWhenCharging: v)),
          ),
        ),
        // 当晚无录音提醒（21:30 一次，本地通知）：默认开，可关。
        _SettingsRow(
          title: l10n.streakReminder,
          desc: l10n.streakReminderDesc,
          trailing: _EchoSwitch(
            switchKey: const Key('streak-reminder'),
            value: settings.streakReminderEnabled,
            onChanged: (v) => _saveAndNotify((s) => s.copyWith(streakReminderEnabled: v)),
          ),
        ),
        _SettingsRow(
          isLast: defaultTargetPlatform != TargetPlatform.android,
          title: l10n.launchAtStartup,
          trailing: _EchoSwitch(
            switchKey: const Key('launch-at-startup'),
            value: settings.launchAtStartup,
            onChanged: (v) => _saveAndNotify((s) => s.copyWith(launchAtStartup: v)),
          ),
        ),
        // 国产 ROM 保活入口：只提供入口与说明，不强制。
        if (defaultTargetPlatform == TargetPlatform.android)
          _SettingsRow(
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

    final modelGroup = _SettingsSection(
      title: l10n.sectionModel,
      children: [const _ModelSection()],
    );
    // 外观：主色调变体（原型 Tweaks 面板「主色调」两档）。
    // 亮暗仍跟随系统——这里只换强调色与结构色的冷暖。
    final appearanceGroup = _SettingsSection(
      title: l10n.sectionAppearance,
      children: [
        _SettingsRow(
          isLast: true,
          key: const Key('theme-variant'),
          title: l10n.themeVariant,
          desc: l10n.themeVariantDesc,
          trailing: _ThemeVariantPicker(
            value: settings.themeVariant,
            onChanged: (v) => _saveAndNotify((s) => s.copyWith(themeVariant: v)),
          ),
        ),
      ],
    );
    final languageGroup = _SettingsSection(
      title: l10n.sectionLanguage,
      children: [
        _SettingsRow(
          isLast: true,
          title: l10n.followSystemLocale,
          trailing: _EchoSwitch(
            switchKey: const Key('follow-system-locale'),
            value: settings.followSystemLocale,
            onChanged: (v) => _saveAndNotify((s) => s.copyWith(followSystemLocale: v)),
          ),
        ),
      ],
    );

    final privacyGroup = _SettingsSection(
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
                    onPressed: () async {
                      final settings = await ref.read(settingsRepositoryProvider).load();
                      await ref
                          .read(settingsRepositoryProvider)
                          .save(settings.copyWith(onboardingDone: false));
                    },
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

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _SettingsColumns(
          left: [recordingGroup, summaryGroup, glossaryGroup, llmGroup, asrGroup],
          right: [feishuGroup, storageGroup, modelGroup, appearanceGroup, languageGroup],
        ),
        // 隐私说明通栏：隐私流向图三节点横排需要整行宽度，放进半列只能纵向
        // 堆叠或横向裁切，隐私承诺不该被折起来看。
        privacyGroup,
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

/// 模型区：当前档位 + 进入「本机语音模型」页。
final class _ModelSection extends ConsumerWidget {
  const _ModelSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final setup = ref.watch(modelSetupProvider);
    final installed = setup.installed;
    final downloading = setup.phase == SetupPhase.downloading;
    final subtitle = downloading
        ? '${l10n.ringDownloading} ${((setup.snapshot?.fraction ?? 0) * 100).floor()}%'
        : installed == null
        ? l10n.modelsNone
        : l10n.modelsCurrent(tierLabel(installed, l10n));
    return ListTile(
      key: const Key('open-models'),
      leading: Icon(
        installed == null ? LucideIcons.download : LucideIcons.audioWaveform,
        color: installed == null ? null : Theme.of(context).colorScheme.primary,
      ),
      title: Text(l10n.modelsTitle),
      subtitle: Text(subtitle),
      trailing: const Icon(LucideIcons.chevronRight),
      onTap: () => context.push('/models'),
    );
  }
}

/// 行内紧凑文本输入（原型 .set-row input）：panel 底、1px 描边、radius 8、
/// 聚焦琥珀描边、无浮动 label（label 作为占位提示）。
/// 失焦或回车时提交。
/// [textFieldKey] 转给内部 TextField（key 不放在包装组件上，便于测试 finder 唯一命中）。
final class _InlineTextField extends StatefulWidget {
  const _InlineTextField({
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
  State<_InlineTextField> createState() => _InlineTextFieldState();
}

final class _InlineTextFieldState extends State<_InlineTextField> {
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
    final scheme = Theme.of(context).colorScheme;
    final palette = context.echo;
    final border = BorderSide(color: palette.isDark ? palette.line : scheme.outlineVariant);
    OutlineInputBorder roundBorder(BorderSide side) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: side);
    return SizedBox(
      width: 240,
      child: TextField(
        key: widget.textFieldKey,
        controller: _controller,
        focusNode: _focus,
        obscureText: widget.obscureText,
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: scheme.onSurface, fontFeatures: const [FontFeature.tabularFigures()]),
        decoration: InputDecoration(
          isDense: true,
          hintText: widget.label,
          hintStyle: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: scheme.onSurfaceVariant),
          filled: true,
          fillColor: palette.isDark ? palette.bg : palette.surface,
          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          border: roundBorder(border),
          enabledBorder: roundBorder(border),
          focusedBorder: roundBorder(BorderSide(color: palette.accent, width: 1.2)),
        ),
        onSubmitted: (v) => widget.onSubmit(v),
      ),
    );
  }
}
