/// 设置分组的可寻址构建函数：设置弹窗（桌面）与 Android 全屏设置页共用
/// 同一批分组构建逻辑，保证两条入口看到的内容一致。
///
/// 每个分组吃 [AppSettings] 与回调（写回由调用方负责——全屏页走
/// SettingsRepository.save，弹窗同一套），返回「组外标题 + 描边块」的
/// [SettingsSection]。分组清单见 [SettingsGroupId]。
///
/// 环 9 起全 Prism（TECH §3.6）：开关 = `prism.Switch`（semanticLabel 必填，
/// UI.md §4.4）；分段 = `prism.SegmentedControl`（高度固定 44）；飞书接收
/// 目标下拉 = `PopupAnchor` + `PopupMenu` 自组（UI.md §4.4，行式锚点 +
/// `Glyphs.caretDown`，4 选项 open_id/user_id/chat_id/email）；密钥输入 =
/// `prism.SecretTextFormField`；「文字大小」「玻璃档位」两行新增于此
/// （TECH §2.6 provider 链路，旧「主色调变体」行按拍板 3 删除）。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:prism_ui/icons/icons.dart' as icons;
import 'package:prism_ui/prism_ui.dart' as prism;
import 'package:record/record.dart' show InputDevice;

import '../../../l10n/app_localizations.dart';
import '../../../platform/android/battery_optimization.dart';
import '../../../services/ui_prefs.dart';
import '../../models/model_setup_controller.dart';
import '../../models/model_setup_format.dart';
import '../../providers/providers.dart';
import '../../providers/ui_prefs_provider.dart';
import '../../widgets/privacy_flow.dart';
import 'about_section.dart';
import 'llm_providers_section.dart';
import 'log_section.dart';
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
  logging,
  about,
}

/// 设置类目：把平铺的子分组收拢成 5 个主题。桌面弹窗左列与全屏设置页
/// 共用同一份顺序与归属（不各自维护两套清单，避免两入口结构漂移）。
enum SettingsCategoryId { capture, summary, data, appearance, about }

/// 一个类目：标识 + 其下按展示顺序排列的子分组。
class SettingsCategory {
  const SettingsCategory(this.id, this.groups);

  final SettingsCategoryId id;
  final List<SettingsGroupId> groups;
}

/// 类目顺序即两端的展示顺序；「关于」固定最后。
const settingsCategories = [
  SettingsCategory(SettingsCategoryId.capture, [
    SettingsGroupId.recording,
    SettingsGroupId.asrRemote,
    SettingsGroupId.model,
    SettingsGroupId.glossary,
  ]),
  SettingsCategory(SettingsCategoryId.summary, [
    SettingsGroupId.summary,
    SettingsGroupId.llm,
    SettingsGroupId.feishu,
  ]),
  SettingsCategory(SettingsCategoryId.data, [
    SettingsGroupId.storage,
    SettingsGroupId.privacy,
    SettingsGroupId.logging,
  ]),
  SettingsCategory(SettingsCategoryId.appearance, [
    SettingsGroupId.appearance,
    SettingsGroupId.language,
  ]),
  SettingsCategory(SettingsCategoryId.about, [SettingsGroupId.about]),
];

/// 类目标题文案（l10n，中英两份 ARB）。
String settingsCategoryLabel(AppLocalizations l10n, SettingsCategoryId id) => switch (id) {
  SettingsCategoryId.capture => l10n.settingsCategoryCapture,
  SettingsCategoryId.summary => l10n.settingsCategorySummary,
  SettingsCategoryId.data => l10n.settingsCategoryData,
  SettingsCategoryId.appearance => l10n.settingsCategoryAppearance,
  SettingsCategoryId.about => l10n.settingsCategoryAbout,
};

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
/// [showSectionTitle] 为 false 时不渲染分组标题（桌面弹窗右栏：左列导航已
/// 标明分组名），仅保留 desc 说明。
Widget buildSettingsSection(
  BuildContext context, {
  required WidgetRef ref,
  required AppSettings settings,
  required SettingsGroupId groupId,
  required SettingsSaver onSave,
  required FeishuSecretSaver onSaveFeishuSecret,
  required OpenModelsPage onOpenModels,
  Future<void> Function()? onReplayOnboarding,
  bool showSectionTitle = true,
}) {
  final l10n = AppLocalizations.of(context)!;
  switch (groupId) {
    case SettingsGroupId.recording:
      return _recordingSection(context, ref, settings, onSave, showSectionTitle);
    case SettingsGroupId.summary:
      return _summarySection(l10n, showSectionTitle);
    case SettingsGroupId.glossary:
      return _glossarySection(context, settings, onSave, showSectionTitle);
    case SettingsGroupId.llm:
      return _llmEntrySection(context, ref, onOpenModels, showSectionTitle);
    case SettingsGroupId.asrRemote:
      return _asrSection(context, settings, onSave, showSectionTitle);
    case SettingsGroupId.feishu:
      return _feishuSection(context, settings, onSave, onSaveFeishuSecret, showSectionTitle);
    case SettingsGroupId.storage:
      return _storageSection(context, settings, onSave, showSectionTitle);
    case SettingsGroupId.model:
      return _modelSection(context, ref, onOpenModels, showSectionTitle);
    case SettingsGroupId.appearance:
      return _appearanceSection(context, ref, showSectionTitle);
    case SettingsGroupId.language:
      return _languageSection(settings, onSave, showSectionTitle);
    case SettingsGroupId.privacy:
      return _privacySection(context, onReplayOnboarding, showSectionTitle);
    case SettingsGroupId.logging:
      return buildLoggingSection(context, showSectionTitle: showSectionTitle);
    case SettingsGroupId.about:
      return buildAboutSection(context, showSectionTitle: showSectionTitle);
  }
}

Widget _recordingSection(
  BuildContext context,
  WidgetRef ref,
  AppSettings settings,
  SettingsSaver onSave,
  bool showSectionTitle,
) {
  return Builder(
    builder: (context) {
      final l10n = AppLocalizations.of(context)!;
      return SettingsSection(
        title: l10n.sectionRecording,
        showTitle: showSectionTitle,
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
          _MicDeviceRow(settings: settings, onSave: onSave, isLast: true),
        ],
      );
    },
  );
}

/// 麦克风选择行：系统默认 + 枚举到的输入设备，支持刷新。
///
/// 选择只写 [AppSettings]（下次开始监听生效，不打断正在录音的引擎）；
/// 设备枚举失败时保留系统默认并给一行提示，不阻塞设置页。
final class _MicDeviceRow extends ConsumerStatefulWidget {
  const _MicDeviceRow({required this.settings, required this.onSave, this.isLast = false});

  final AppSettings settings;
  final SettingsSaver onSave;
  final bool isLast;

  @override
  ConsumerState<_MicDeviceRow> createState() => _MicDeviceRowState();
}

final class _MicDeviceRowState extends ConsumerState<_MicDeviceRow> {
  List<InputDevice> _devices = const [];
  var _loading = false;
  var _loadFailed = false;

  String get _label {
    final id = widget.settings.inputDeviceId.trim();
    if (id.isEmpty) return AppLocalizations.of(context)!.inputDeviceSystemDefault;
    final label = widget.settings.inputDeviceLabel.trim();
    return label.isEmpty ? id : label;
  }

  @override
  void initState() {
    super.initState();
    // 首帧后再枚举：既不阻塞设置页构建，又保证用户按下锚点时列表已就绪
    // （PopupAnchor 在 pointer down 就打开，此时再异步加载来不及刷新菜单）。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_load());
    });
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final devices = await ref.read(inputDeviceListerProvider)();
      if (!mounted) return;
      EchoLog.debug('配置', '麦克风设备枚举完成：${devices.length} 个');
      setState(() {
        _devices = devices;
        _loading = false;
      });
    } catch (error, stackTrace) {
      EchoLog.error('配置', '读取麦克风列表失败', error, stackTrace);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadFailed = true;
      });
    }
  }

  void _select(InputDevice? device) {
    EchoLog.info(
      '界面',
      '设置页切换麦克风：${device == null
          ? '系统默认'
          : device.label.isEmpty
          ? '未命名设备'
          : device.label}',
    );
    unawaited(
      widget.onSave(
        (s) => s.copyWith(inputDeviceId: device?.id ?? '', inputDeviceLabel: device?.label ?? ''),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    return SettingsRow(
      key: const Key('input-device'),
      title: l10n.inputDevice,
      desc: _loadFailed ? l10n.inputDeviceLoadFailed : l10n.inputDeviceDesc,
      isLast: widget.isLast,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: prism.PopupAnchor(
              targetBuilder: (open) => DropdownAnchor(
                key: const Key('input-device-anchor'),
                onTap: () async {
                  // 首次打开/刷新失败后打开才去枚举，避免设置页构建时碰插件。
                  // 先等枚举完成再弹：PopupMenu 的 items 在路由构建时固化，
                  // 若先 open 后加载，列表不会随 setState 刷新，用户只看到
                  // 「加载中」且必须关掉重开。
                  if (_devices.isEmpty || _loadFailed) {
                    await _load();
                  }
                  if (mounted) open();
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        _label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: prism.AppTextStyle.footnote
                            .of(context)
                            .copyWith(color: scheme.onSurface),
                      ),
                    ),
                    const SizedBox(width: 6),
                    icons.GlyphIcon(
                      icons.Glyphs.caretDown,
                      size: 14,
                      color: scheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
              popupBuilder: (_) => prism.PopupMenu(
                items: [
                  prism.PopupMenuItem(
                    label: l10n.inputDeviceSystemDefault,
                    checked: widget.settings.inputDeviceId.trim().isEmpty,
                    onPressed: () => _select(null),
                  ),
                  for (final device in _devices)
                    prism.PopupMenuItem(
                      label: device.label.isEmpty ? device.id : device.label,
                      subtitle: device.id,
                      checked: device.id == widget.settings.inputDeviceId,
                      onPressed: () => _select(device),
                    ),
                  if (_loading)
                    prism.PopupMenuItem(
                      label: l10n.loading,
                      section: prism.PopupMenuSection(title: l10n.inputDevice),
                    ),
                  if (!_loading && _devices.isEmpty)
                    prism.PopupMenuItem(
                      label: _loadFailed ? l10n.inputDeviceLoadFailed : l10n.inputDeviceEmpty,
                      section: prism.PopupMenuSection(title: l10n.inputDevice),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 2),
          prism.IconButton(
            key: const Key('input-device-refresh'),
            onPressed: _loading ? null : () => unawaited(_load()),
            icon: const Icon(LucideIcons.refreshCw),
            iconSize: 14,
            padding: EdgeInsets.zero,
            style: prism.ButtonStyle.from(
              minimumSize: const Size(28, 28),
              maximumSize: const Size(28, 28),
            ),
            tooltip: l10n.inputDeviceRefresh,
          ),
        ],
      ),
    );
  }
}

Widget _summarySection(AppLocalizations l10n, bool showSectionTitle) => SettingsSection(
  title: l10n.sectionSummary,
  showTitle: showSectionTitle,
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

Widget _glossarySection(
  BuildContext context,
  AppSettings settings,
  SettingsSaver onSave,
  bool showSectionTitle,
) {
  return Builder(
    builder: (context) {
      return GlossarySection(
        settings: settings,
        showTitle: showSectionTitle,
        onAdd: (term) => onSave((s) => s.copyWith(glossary: [...s.glossary, term])),
        onDelete: (term) =>
            onSave((s) => s.copyWith(glossary: s.glossary.where((t) => t != term).toList())),
      );
    },
  );
}

/// 大模型接口分组：供应商域配置的管理入口（详情在 LlmProvidersSection）。
Widget _llmEntrySection(
  BuildContext context,
  WidgetRef ref,
  OpenModelsPage onOpenModels,
  bool showSectionTitle,
) {
  return Builder(
    builder: (context) =>
        LlmProvidersSection(onOpenModels: onOpenModels, showTitle: showSectionTitle),
  );
}

Widget _asrSection(
  BuildContext context,
  AppSettings settings,
  SettingsSaver onSave,
  bool showSectionTitle,
) {
  return Builder(
    builder: (context) {
      final l10n = AppLocalizations.of(context)!;
      return SettingsSection(
        title: l10n.sectionAsrRemote,
        showTitle: showSectionTitle,
        children: [
          SettingsRow(
            title: l10n.asrRemoteEnabled,
            desc: l10n.asrRemoteDesc,
            trailing: prism.Switch(
              key: const Key('asr-remote-enabled'),
              value: settings.asrRemoteEnabled,
              // semanticLabel 必填（UI.md §4.4，读屏）。
              semanticLabel: l10n.asrRemoteEnabled,
              onChanged: (v) => onSave((s) => s.copyWith(asrRemoteEnabled: v)),
            ),
          ),
          // 实时字幕档位：本地（本机模型，默认） / 远程（流式上传自部署服务）。
          // 分段控件必须包确定宽（同「玻璃档位」行先例）：SegmentedControl
          // 的 intrinsic 宽极小（内部 Stack + Row(全 Expanded)，tight flex
          // 子在 intrinsic 测量里贡献近 0），裸放 ListRow trailing 槽会被
          // 误判为小控件、按宽松约束布局 → 撑满整行、标题拿 0 宽（说明文字
          // 竖排成一列，用户报障点）。SizedBox 给确定宽 220——两段仅 4 字
          // （本地识别/远程识别、Local/Remote），1× 下留足余量。
          // prism_ui 6c47901 行为，上游修复后可撤。
          SettingsRow(
            key: const Key('live-asr-source'),
            title: l10n.liveAsrSource,
            desc: l10n.liveAsrSourceDesc,
            trailing: SizedBox(
              width: 220,
              child: prism.SegmentedControl<String>(
                key: const ValueKey('live-asr-segmented'),
                segments: [('local', l10n.liveAsrLocal), ('remote', l10n.liveAsrRemote)],
                value: settings.liveAsrSource,
                onChanged: (v) => onSave((s) => s.copyWith(liveAsrSource: v)),
              ),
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
  bool showSectionTitle,
) {
  return Builder(
    builder: (context) {
      final l10n = AppLocalizations.of(context)!;
      return SettingsSection(
        title: l10n.sectionFeishu,
        showTitle: showSectionTitle,
        children: [
          SettingsRow(
            title: l10n.feishuEnabled,
            trailing: prism.Switch(
              key: const Key('feishu-enabled'),
              value: settings.feishuEnabled,
              semanticLabel: l10n.feishuEnabled,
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
          // 接收目标类型：DropdownButtonFormField 退役 → PopupAnchor + PopupMenu
          // 自组（UI.md §4.4：行式锚点 + caretDown，4 选项）。
          SettingsRow(
            title: l10n.feishuReceiveIdType,
            trailing: _ReceiveTargetDropdown(
              value: settings.feishuReceiveIdType,
              onChanged: (v) => onSave((s) => s.copyWith(feishuReceiveIdType: v)),
            ),
          ),
          SettingsRow(
            isLast: true,
            title: l10n.feishuAppSecret,
            trailing: _FeishuSecretField(onSubmit: (v) => onSaveFeishuSecret(v.trim())),
          ),
        ],
      );
    },
  );
}

/// 飞书接收目标下拉（4 选项：open_id / user_id / chat_id / email）。
final class _ReceiveTargetDropdown extends StatelessWidget {
  const _ReceiveTargetDropdown({required this.value, required this.onChanged});

  /// 当前值（空串 = 未设置）。
  final String value;
  final ValueChanged<String> onChanged;

  static const _options = ['open_id', 'user_id', 'chat_id', 'email'];

  @override
  Widget build(BuildContext context) {
    final scheme = prism.ColorScheme.of(context);
    return prism.PopupAnchor(
      targetBuilder: (open) => DropdownAnchor(
        key: const Key('feishu-receive-id-type'),
        onTap: open,
        // 值文本用普通 Text + Flexible（不用 PopupValueText：其 AnimatedSize
        // 在窗口尺寸变化 / 减少动效零时长下触发库内 RenderAnimatedSize 断言，
        // 见 adaptive_test；值切换动画是纯装饰，省略）。
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                value,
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
          for (final option in _options)
            prism.PopupMenuItem(
              label: option,
              checked: option == value,
              onPressed: () => onChanged(option),
            ),
        ],
      ),
    );
  }
}

/// 飞书 App Secret：SecretTextFormField（自带显隐切换，UI.md §4.4；
/// 本地化来自 UiLocalizations.showPassword/hidePassword）。
final class _FeishuSecretField extends StatefulWidget {
  const _FeishuSecretField({required this.onSubmit});

  final Future<void> Function(String value) onSubmit;

  @override
  State<_FeishuSecretField> createState() => _FeishuSecretFieldState();
}

final class _FeishuSecretFieldState extends State<_FeishuSecretField> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    // 失焦提交（与 InlineTextField 同语义）：内容变化才写回。
    _focus.addListener(() {
      if (!_focus.hasFocus && _controller.text.isNotEmpty) {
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
    return SizedBox(
      width: 240,
      child: prism.SecretTextFormField(
        key: const Key('feishu-app-secret'),
        controller: _controller,
        focusNode: _focus,
        decoration: prism.InputDecoration(
          isDense: true,
          hintText: AppLocalizations.of(context)!.feishuAppSecret,
          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        ),
        onFieldSubmitted: (v) => widget.onSubmit(v),
      ),
    );
  }
}

/// 下拉锚点（DropdownAnchor 在 settings_widgets.dart，飞书接收目标与文字
/// 大小下拉共用）。

Widget _storageSection(
  BuildContext context,
  AppSettings settings,
  SettingsSaver onSave,
  bool showSectionTitle,
) {
  return Builder(
    builder: (context) {
      final l10n = AppLocalizations.of(context)!;
      return SettingsSection(
        title: l10n.sectionStorage,
        showTitle: showSectionTitle,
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
            trailing: prism.Switch(
              key: const Key('charge-only'),
              value: settings.processOnlyWhenCharging,
              semanticLabel: l10n.chargeOnly,
              onChanged: (v) => onSave((s) => s.copyWith(processOnlyWhenCharging: v)),
            ),
          ),
          // 当晚无录音提醒（21:30 一次，本地通知）：默认开，可关。
          SettingsRow(
            title: l10n.streakReminder,
            desc: l10n.streakReminderDesc,
            trailing: prism.Switch(
              key: const Key('streak-reminder'),
              value: settings.streakReminderEnabled,
              semanticLabel: l10n.streakReminder,
              onChanged: (v) => onSave((s) => s.copyWith(streakReminderEnabled: v)),
            ),
          ),
          SettingsRow(
            isLast: defaultTargetPlatform != TargetPlatform.android,
            title: l10n.launchAtStartup,
            trailing: prism.Switch(
              key: const Key('launch-at-startup'),
              value: settings.launchAtStartup,
              semanticLabel: l10n.launchAtStartup,
              onChanged: (v) => onSave((s) => s.copyWith(launchAtStartup: v)),
            ),
          ),
          // 国产 ROM 保活入口：只提供入口与说明，不强制。
          if (defaultTargetPlatform == TargetPlatform.android)
            SettingsRow(
              isLast: true,
              key: const Key('ignore-battery-optimization'),
              title: l10n.ignoreBatteryOptimization,
              onTap: () {
                EchoLog.info('界面', '设置页请求忽略电池优化');
                requestIgnoreBatteryOptimization();
              },
              trailing: Icon(
                LucideIcons.chevronRight,
                size: 16,
                color: prism.ColorScheme.of(context).onSurfaceVariant,
              ),
            ),
        ],
      );
    },
  );
}

Widget _modelSection(
  BuildContext context,
  WidgetRef ref,
  OpenModelsPage onOpenModels,
  bool showSectionTitle,
) {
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
        showTitle: showSectionTitle,
        children: [
          SettingsRow(
            key: const Key('open-models'),
            title: l10n.modelsTitle,
            desc: subtitle,
            onTap: onOpenModels,
            leading: Icon(
              installed == null ? LucideIcons.download : LucideIcons.audioWaveform,
              size: 18,
              color: installed == null
                  ? prism.ColorScheme.of(context).onSurfaceVariant
                  : prism.ColorScheme.of(context).primary,
            ),
            trailing: Icon(
              LucideIcons.chevronRight,
              size: 16,
              color: prism.ColorScheme.of(context).onSurfaceVariant,
            ),
          ),
        ],
      );
    },
  );
}

/// 外观：玻璃档位（拍板 2：三档、双端默认 standard）与文字大小（拍板 4：
/// 应用级 textScale，null = 跟随系统；本轮唯一新增设置项）。持久化走
/// UiPrefsService（config/ui_prefs.json，TECH §2.6）；provider set 后
/// PrismApp watch 重建即时生效。旧「主色调变体」行按拍板 3 删除。
Widget _appearanceSection(BuildContext context, WidgetRef ref, bool showSectionTitle) {
  final l10n = AppLocalizations.of(context)!;
  final glassMode = ref.watch(glassModeProvider);
  final textScale = ref.watch(uiTextScaleProvider);
  return Builder(
    builder: (context) {
      return SettingsSection(
        title: l10n.sectionAppearance,
        showTitle: showSectionTitle,
        children: [
          SettingsRow(
            key: const Key('glass-mode'),
            title: l10n.glassModeTitle,
            desc: l10n.glassModeDesc,
            trailing: SizedBox(
              width: 220,
              child: prism.SegmentedControl<String>(
                key: const Key('glass-mode-segmented'),
                segments: [
                  (GlassMode.off.name, l10n.glassModeOff),
                  (GlassMode.standard.name, l10n.glassModeStandard),
                  (GlassMode.ultra.name, l10n.glassModeUltra),
                ],
                value: glassMode.name,
                onChanged: (v) =>
                    ref.read(glassModeProvider.notifier).set(GlassMode.values.byName(v)),
              ),
            ),
          ),
          SettingsRow(
            key: const Key('text-size'),
            title: l10n.textSizeTitle,
            desc: l10n.textSizeDesc,
            isLast: true,
            trailing: _TextSizeDropdown(
              value: textScale,
              onChanged: (v) => ref.read(uiTextScaleProvider.notifier).set(v),
            ),
          ),
        ],
      );
    },
  );
}

/// 文字大小档位：跟随系统（null）+ 四档应用级缩放（min/max 钳制 0.85/1.6，
/// app.dart 与 TECH §2.1 口径）。「跟随系统」= set(null)，provider 落盘时
/// 直接构造 `UiPrefs(glassMode:…, textScale: null)`（绕开 copyWith 的
/// null 语义，BACKLOG），toJson 省略字段 → 重启读回 null。
final class _TextSizeDropdown extends StatelessWidget {
  const _TextSizeDropdown({required this.value, required this.onChanged});

  /// 当前档位（null = 跟随系统）。
  final double? value;
  final ValueChanged<double?> onChanged;

  List<({double? scale, String label})> _options(AppLocalizations l10n) => [
    (scale: null, label: l10n.textSizeFollowSystem),
    (scale: 0.85, label: l10n.textSizeSmall),
    (scale: 1.0, label: l10n.textSizeStandard),
    (scale: 1.25, label: l10n.textSizeLarge),
    (scale: 1.5, label: l10n.textSizeExtraLarge),
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final options = _options(l10n);
    final current = options.firstWhere((o) => o.scale == value);
    return prism.PopupAnchor(
      targetBuilder: (open) => DropdownAnchor(
        key: const Key('text-size-anchor'),
        onTap: open,
        // 值文本用普通 Text + Flexible（同 feishu 锚点：不用 PopupValueText，
        // 避免 AnimatedSize 在窗口尺寸变化 / 减少动效零时长下的库内断言）。
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                current.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: prism.AppTextStyle.footnote
                    .of(context)
                    .copyWith(color: prism.ColorScheme.of(context).onSurface),
              ),
            ),
            const SizedBox(width: 6),
            icons.GlyphIcon(
              icons.Glyphs.caretDown,
              size: 14,
              color: prism.ColorScheme.of(context).onSurfaceVariant,
            ),
          ],
        ),
      ),
      popupBuilder: (_) => prism.PopupMenu(
        items: [
          for (final option in options)
            prism.PopupMenuItem(
              label: option.label,
              checked: option.scale == value,
              onPressed: () => onChanged(option.scale),
            ),
        ],
      ),
    );
  }
}

Widget _languageSection(AppSettings settings, SettingsSaver onSave, bool showSectionTitle) {
  return Builder(
    builder: (context) {
      final l10n = AppLocalizations.of(context)!;
      return SettingsSection(
        title: l10n.sectionLanguage,
        showTitle: showSectionTitle,
        children: [
          SettingsRow(
            isLast: true,
            title: l10n.followSystemLocale,
            trailing: prism.Switch(
              key: const Key('follow-system-locale'),
              value: settings.followSystemLocale,
              semanticLabel: l10n.followSystemLocale,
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
  Future<void> Function()? onReplayOnboarding,
  bool showSectionTitle,
) {
  return Builder(
    builder: (context) {
      final l10n = AppLocalizations.of(context)!;
      return SettingsSection(
        title: l10n.sectionPrivacyFull,
        showTitle: showSectionTitle,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PrivacyFlowWidget(),
                const SizedBox(height: 12),
                // 原型：隐私卡底部一行——重看引导按钮（判定只发文字的说明
                // 已删：流向图里已表达，不与布局重复）。
                prism.OutlinedButton.icon(
                  key: const Key('replay-onboarding'),
                  onPressed: onReplayOnboarding,
                  icon: const Icon(LucideIcons.history, size: 14),
                  label: Text(l10n.privacyReplayOnboarding),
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
/// [showTitle] 为 false 时分组头只渲染右侧「添加术语」按钮（桌面弹窗右栏：
/// 左列导航已标明分组名，标题位留空）。
final class GlossarySection extends StatelessWidget {
  const GlossarySection({
    super.key,
    required this.settings,
    required this.onAdd,
    required this.onDelete,
    this.showTitle = true,
  });

  final AppSettings settings;
  final Future<void> Function(String term) onAdd;
  final Future<void> Function(String term) onDelete;
  final bool showTitle;

  Future<void> _showAddDialog(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    // 先取 BannerHost：await 之后 context 可能已失效（且避免
    // use_build_context_synchronously）。
    final bannerHost = prism.BannerHost.maybeOf(context);
    final input = await showEchoInputDialog(
      context,
      title: l10n.addTerm,
      hint: l10n.glossaryHint,
      inputKey: const Key('glossary-input'),
    );
    if (input == null) return;
    final term = input.trim();
    if (term.isEmpty) return;
    // 查重口径：两侧都 trim + 转小写，大小写不同也算重复；重复只提示，
    // 不写回、不新增 chip（用户可回到列表看到唯一那颗）。
    final normalized = term.toLowerCase();
    final duplicate = settings.glossary.any((t) => t.trim().toLowerCase() == normalized);
    if (duplicate) {
      EchoLog.debug('配置', '术语重复，未新增（${term.length} 字）');
      bannerHost?.show(l10n.glossaryDuplicate, level: prism.BannerLevel.warning);
      return;
    }
    EchoLog.info('配置', '新增术语（${term.length} 字）');
    await onAdd(term);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 24, bottom: 8),
          child: Row(
            children: [
              if (showTitle)
                Expanded(
                  child: Text(
                    l10n.sectionGlossary,
                    style: prism.AppTextStyle.subheadline
                        .of(context, emphasized: true)
                        .copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
              // 标题隐藏（弹窗右栏）时按钮靠右对齐，标题位留空（Row 内
              // Expanded + Align，避免 Align 在无界宽下缩到子级）。
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: prism.TextButton.icon(
                    key: const Key('add-term'),
                    onPressed: () => _showAddDialog(context),
                    icon: const Icon(LucideIcons.plus, size: 18),
                    label: Text(l10n.addTerm),
                  ),
                ),
              ),
            ],
          ),
        ),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: settings.glossary.isEmpty
                ? Text(
                    l10n.glossaryHint,
                    style: prism.AppTextStyle.body
                        .of(context)
                        .copyWith(color: scheme.onSurfaceVariant),
                  )
                : Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final term in settings.glossary)
                        // 可删胶囊：整颗 chip 即删除目标（prism.Chip 语义，
                        // UI.md §4.8），无独立删除图标 tooltip。
                        prism.Chip(
                          key: Key('glossary-term-$term'),
                          label: term,
                          onDeleted: () {
                            EchoLog.info('界面', '设置页删除术语（${term.length} 字）');
                            onDelete(term);
                          },
                        ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}

/// 设置保存审计：一条 debug，列出变化的字段名与新旧摘要。
///
/// 隐私口径：术语只记条数、URL 只留 origin、飞书标识只露末 4 位；密钥
/// 类（LLM API key / 飞书 App Secret）不在 [AppSettings] 内，走各自的
/// 保存点单独打码记录。
void logSettingsChange(AppSettings before, AppSettings after) {
  final changes = <String>[];
  void add(String label, Object? oldValue, Object? newValue) {
    if (oldValue == newValue) return;
    changes.add('$label=$oldValue→$newValue');
  }

  add('无人声结束分钟', before.silenceTimeoutMinutes, after.silenceTimeoutMinutes);
  add('术语条数', before.glossary.length, after.glossary.length);
  add('远程ASR', before.asrRemoteEnabled, after.asrRemoteEnabled);
  if (before.asrBaseUrl != after.asrBaseUrl) {
    changes.add('ASR地址=${echoLogOrigin(before.asrBaseUrl)}→${echoLogOrigin(after.asrBaseUrl)}');
  }
  add('实时字幕源', before.liveAsrSource, after.liveAsrSource);
  add('飞书推送', before.feishuEnabled, after.feishuEnabled);
  if (before.feishuAppId != after.feishuAppId) {
    changes.add('飞书AppId=${_maskedTail(before.feishuAppId)}→${_maskedTail(after.feishuAppId)}');
  }
  if (before.feishuReceiveId != after.feishuReceiveId) {
    changes.add(
      '飞书接收ID=${_maskedTail(before.feishuReceiveId)}→${_maskedTail(after.feishuReceiveId)}',
    );
  }
  add('飞书接收类型', before.feishuReceiveIdType, after.feishuReceiveIdType);
  add('原始音频保留天', before.rawRetentionDays, after.rawRetentionDays);
  add('降噪音频保留天', before.denoisedRetentionDays, after.denoisedRetentionDays);
  add('最近删除保留天', before.trashRetentionDays, after.trashRetentionDays);
  add('磁盘阈值MB', before.minFreeSpaceMb, after.minFreeSpaceMb);
  add('仅充电处理', before.processOnlyWhenCharging, after.processOnlyWhenCharging);
  add('无录音提醒', before.streakReminderEnabled, after.streakReminderEnabled);
  add('开机自启', before.launchAtStartup, after.launchAtStartup);
  add('跟随系统语言', before.followSystemLocale, after.followSystemLocale);
  add('语言', before.languageTag, after.languageTag);
  add('主题变体', before.themeVariant, after.themeVariant);
  add('引导已完成', before.onboardingDone, after.onboardingDone);
  if (before.inputDeviceId != after.inputDeviceId) {
    final from = before.inputDeviceLabel.isEmpty ? '系统默认' : before.inputDeviceLabel;
    final to = after.inputDeviceLabel.isEmpty ? '系统默认' : after.inputDeviceLabel;
    changes.add('麦克风=$from→$to');
  }

  EchoLog.debug('配置', changes.isEmpty ? '设置保存（字段无变化）' : '设置保存：${changes.join('；')}');
}

String _maskedTail(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return '空';
  if (trimmed.length <= 4) return '***';
  return '***${trimmed.substring(trimmed.length - 4)}';
}
