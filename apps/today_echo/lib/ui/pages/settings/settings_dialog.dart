/// 桌面设置弹窗：宽屏（macOS）点「设置」弹出的左右双栏对话框——左列分组
/// 导航（行式，对齐侧栏 _SideNavItem 的安静纸感），右栏渲染选中分组的
/// 完整内容（与 Android 全屏设置页共用同一批构建函数）。
///
/// 壳样式对齐 calendar_panel 先例（DESIGN.md §4.1/§6.3）：Dialog elevation 0、
/// radius 16、outlineVariant 1px 描边、无投影。弹窗走根 Navigator（showDialog
/// 默认 useRootNavigator: true）——设置页在 StatefulShellRoute 的嵌套
/// Navigator 里，弹窗内部关「本机语音模型」子页跳转前先关弹窗（见
/// storage_path_row.dart 的陷阱注释）。
///
/// Android / 窄屏不走这里：保持 /settings 全屏 tab（settings_page.dart）。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers/providers.dart';
import '../../theme/theme.dart';
import 'settings_sections.dart';

/// 弹窗内容目标宽度（960×640 的设计尺寸；小屏按约束缩放）。
const _settingsDialogWidth = 960.0;
const _settingsDialogHeight = 640.0;

/// 弹出桌面设置弹窗；[initialSection] 支持直达某分组（如总结页「去配置」
/// 直达大模型接口）。
Future<void> showSettingsDialog(BuildContext context, {SettingsGroupId? initialSection}) {
  final scheme = Theme.of(context).colorScheme;
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => Dialog(
      backgroundColor: scheme.surface,
      // DESIGN.md §6.3：不用 Material 投影层级，容器层级靠 1px 描边表达。
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 48, vertical: 40),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: scheme.outlineVariant),
        ),
        // 设计尺寸 960×640，小屏按可用空间收缩（Constraints 限宽限高）。
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: _settingsDialogWidth,
            maxHeight: _settingsDialogHeight,
          ),
          child: SettingsDialogPanel(initialSection: initialSection),
        ),
      ),
    ),
  );
}

/// 弹窗本体：左列导航 + 右栏内容。
final class SettingsDialogPanel extends ConsumerStatefulWidget {
  const SettingsDialogPanel({super.key, this.initialSection});

  /// 打开时选中的分组（null = 第一项）。
  final SettingsGroupId? initialSection;

  @override
  ConsumerState<SettingsDialogPanel> createState() => _SettingsDialogPanelState();
}

final class _SettingsDialogPanelState extends ConsumerState<SettingsDialogPanel> {
  late SettingsGroupId _selected = widget.initialSection ?? SettingsGroupId.recording;

  /// 关弹窗（根 Navigator；showDialog 默认 useRootNavigator:true，这里
  /// 显式取根，避免嵌套 Navigator 陷阱）。
  void _close() => Navigator.of(context, rootNavigator: true).pop();

  /// 「本机语音模型」：先关弹窗再 push '/models'（避免弹窗压住子页）。
  /// 路由先取后用（pop 之后 context 的路由查询不可靠）。
  void _openModels() {
    final router = GoRouter.maybeOf(context);
    _close();
    router?.push('/models');
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(settingsProvider);
    final l10n = AppLocalizations.of(context)!;
    final palette = context.echo;
    final text = Theme.of(context).textTheme;

    final items = _sectionItems(l10n);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: settingsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('${l10n.loadFailed}: $error')),
        data: (settings) => Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 左列：分组导航（216 侧栏同款行式条目）。
            Container(
              width: 176,
              decoration: BoxDecoration(
                color: palette.panel,
                border: Border(right: BorderSide(color: palette.hairline)),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  bottomLeft: Radius.circular(16),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
                    child: Text(
                      l10n.tabSettings,
                      style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final item in items)
                          _DialogNavItem(
                            key: Key('settings-nav-${item.group.name}'),
                            icon: item.icon,
                            label: item.label,
                            selected: item.group == _selected,
                            onTap: () => setState(() => _selected = item.group),
                          ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  // 底部关闭按钮（弹窗无系统红叉之外的自绘出口）。
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
                    child: TextButton.icon(
                      key: const Key('settings-dialog-close'),
                      onPressed: _close,
                      icon: const Icon(LucideIcons.x, size: 14),
                      label: Text(l10n.cancel),
                    ),
                  ),
                ],
              ),
            ),
            // 右栏：选中分组的完整内容（与全屏页同一构建函数）。
            Expanded(
              child: Builder(
                builder: (context) => SingleChildScrollView(
                  key: const Key('settings-dialog-content'),
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                  child: buildSettingsSection(
                    context,
                    ref: ref,
                    settings: settings,
                    groupId: _selected,
                    onSave: (update) async {
                      final next = update(settings);
                      await ref.read(settingsRepositoryProvider).save(next);
                    },
                    onSaveFeishuSecret: (value) async {
                      // 飞书 App Secret 写 llm.json 根字段（读取侧
                      // DynamicSummaryPublisher 只认它，SecretStore 已废弃）。
                      final repo = ref.read(llmConfigRepositoryProvider);
                      final config = await repo.load();
                      await repo.save(config.copyWith(feishuAppSecret: value));
                    },
                    onOpenModels: _openModels,
                    onReplayOnboarding: () async {
                      final current = await ref.read(settingsRepositoryProvider).load();
                      await ref
                          .read(settingsRepositoryProvider)
                          .save(current.copyWith(onboardingDone: false));
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<_SectionItem> _sectionItems(AppLocalizations l10n) => [
    _SectionItem(SettingsGroupId.recording, LucideIcons.mic, l10n.sectionRecording),
    _SectionItem(SettingsGroupId.summary, LucideIcons.feather, l10n.sectionSummary),
    _SectionItem(SettingsGroupId.glossary, LucideIcons.bookOpen, l10n.sectionGlossary),
    _SectionItem(SettingsGroupId.llm, LucideIcons.sparkles, l10n.sectionLlm),
    _SectionItem(SettingsGroupId.asrRemote, LucideIcons.languages, l10n.sectionAsrRemote),
    _SectionItem(SettingsGroupId.feishu, LucideIcons.send, l10n.sectionFeishu),
    _SectionItem(SettingsGroupId.storage, LucideIcons.hardDrive, l10n.sectionStorage),
    _SectionItem(SettingsGroupId.model, LucideIcons.audioWaveform, l10n.sectionModel),
    _SectionItem(SettingsGroupId.appearance, LucideIcons.palette, l10n.sectionAppearance),
    _SectionItem(SettingsGroupId.language, LucideIcons.globe, l10n.sectionLanguage),
    _SectionItem(SettingsGroupId.privacy, LucideIcons.lock, l10n.sectionPrivacyFull),
  ];
}

/// 左列的一个导航项（对齐 adaptive_scaffold 的 _SideNavItem 安静纸感）。
final class _DialogNavItem extends StatelessWidget {
  const _DialogNavItem({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.echo;
    final background = selected ? palette.surface : Colors.transparent;
    final fg = selected ? scheme.onSurface : scheme.onSurfaceVariant;
    final iconColor = selected ? palette.accentOnSurface : fg;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: Material(
          color: background,
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                child: Row(
                  children: [
                    Icon(icon, size: 15, color: iconColor),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontSize: 13,
                          color: fg,
                          fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final class _SectionItem {
  const _SectionItem(this.group, this.icon, this.label);

  final SettingsGroupId group;
  final IconData icon;
  final String label;
}
