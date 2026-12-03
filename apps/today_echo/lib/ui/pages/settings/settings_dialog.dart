/// 桌面设置弹窗：宽屏（macOS）点「设置」弹出的左右双栏对话框——左列分组
/// 导航（行式，对齐侧栏 _SideNavItem 的安静纸感），右栏渲染选中分组的
/// 完整内容（与 Android 全屏设置页共用同一批构建函数）。
///
/// 环 10 起（TECH §3.7）：弹窗容器换 `prism.showFloatingDialog` + 自绘 Prism
/// 表面卡（surface 色 + outlineVariant 1px 描边 + radius 16，对齐 DESIGN.md
/// §6.3 的「容器层级靠 1px 描边表达」）。**不用 `showFormSheet`**：其宽屏
/// FormSheetRoute 硬限宽 440（prism_ui 6c47901 源码核实），装不下 960 双栏
/// 设计尺寸；showFloatingDialog 的 child 不限宽，保双栏形态（动画同为
/// Prism alert 弹簧转场）。环 3 起主壳为单 Navigator（PrismApp 的
/// WidgetsApp Navigator + IndexedStack），弹窗 push/pop 无嵌套陷阱。
///
/// Android / 窄屏不走这里：保持 /settings 全屏 tab（settings_page.dart）。
library;

import 'dart:math';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../../l10n/app_localizations.dart';
import '../../models/models_page.dart';
import '../../providers/providers.dart';
import 'settings_sections.dart';

/// 弹窗内容目标宽度（960×640 的设计尺寸；小屏按可用空间收缩）。
const _settingsDialogWidth = 960.0;
const _settingsDialogHeight = 640.0;

/// 弹出桌面设置弹窗；[initialSection] 支持直达某分组（如总结页「去配置」
/// 直达大模型接口）。
Future<void> showSettingsDialog(BuildContext context, {SettingsGroupId? initialSection}) {
  return prism.showFloatingDialog<void>(
    context: context,
    child: Center(
      child: Padding(
        // 对齐旧 Dialog insetPadding（48/40）：小屏按可用空间收缩。
        padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 40),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = min(constraints.maxWidth, _settingsDialogWidth);
            final height = min(constraints.maxHeight, _settingsDialogHeight);
            return SizedBox(
              width: width,
              height: height,
              child: SettingsDialogPanel(initialSection: initialSection),
            );
          },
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

  @override
  void initState() {
    super.initState();
    EchoLog.debug('页面', '打开设置弹窗（分组=${_selected.name}）');
  }

  @override
  void dispose() {
    EchoLog.debug('页面', '关闭设置弹窗');
    super.dispose();
  }

  /// 关弹窗（环 3 起单 Navigator，Navigator.of(context) 即弹窗所在栈）。
  void _close() {
    EchoLog.debug('界面', '设置弹窗点击「取消」');
    Navigator.of(context).pop();
  }

  /// 「本机语音模型」：先关弹窗再 push ModelsPage（避免弹窗压住子页）。
  /// navigator 先取后用（pop 之后 context 不可用；顺序保持：先 pop 再 push）。
  void _openModels() {
    EchoLog.info('界面', '设置弹窗打开「本机语音模型」页');
    final navigator = Navigator.of(context);
    navigator.pop();
    navigator.push(prism.CardPageRoute<void>(builder: (_) => const ModelsPage()));
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(settingsProvider);
    ref.listen(settingsProvider, (_, next) {
      if (next.hasError) {
        EchoLog.error('页面', '设置弹窗读取设置失败', next.error, next.stackTrace);
      }
    });
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);

    final items = {for (final item in _sectionItems(l10n)) item.group: item};

    // 弹窗表面：showFloatingDialog 提供浮层上下文，本体自绘 Prism 表面
    // （surface + 1px 描边 + radius 16，DESIGN.md §6.3 容器层级表达）。
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: settingsAsync.when(
        loading: () =>
            Center(child: prism.ActivityIndicator(size: 24, semanticLabel: l10n.loading)),
        error: (error, _) => Center(
          child: Text(
            '${l10n.loadFailed}: $error',
            style: prism.AppTextStyle.body.of(context).copyWith(color: scheme.error),
          ),
        ),
        data: (settings) => Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 左列：分组导航（216 侧栏同款行式条目）。
            Container(
              width: 176,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                border: Border(right: BorderSide(color: scheme.outlineVariant)),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  bottomLeft: Radius.circular(16),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 导航列表区（顶部自留白；左列不再写「设置」标题——弹窗本身
                  // 就是设置，标题与内容重复）：textScaler 2.0（钳制 1.6）下
                  // 11 项可能超出 640 弹窗高，包 Expanded + 滚动防溢出（M8 口径）。
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(10, 18, 10, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // 5 个类目标题（caption，不可点击）+ 其下子项。类目
                          // 标题只是视觉收拢，导航语义仍落在子项上；现有
                          // settings-nav-<group> key 全部保留。
                          for (final category in settingsCategories) ...[
                            Padding(
                              key: Key('settings-group-${category.id.name}'),
                              padding: const EdgeInsets.fromLTRB(10, 12, 10, 4),
                              child: Text(
                                settingsCategoryLabel(l10n, category.id),
                                style: prism.AppTextStyle.caption1
                                    .of(context)
                                    .copyWith(color: scheme.onSurfaceVariant),
                              ),
                            ),
                            for (final item in category.groups.map((group) => items[group]!))
                              _DialogNavItem(
                                key: Key('settings-nav-${item.group.name}'),
                                icon: item.icon,
                                label: item.label,
                                selected: item.group == _selected,
                                onTap: () {
                                  if (item.group != _selected) {
                                    EchoLog.info('界面', '设置弹窗切换分组：${item.group.name}');
                                  }
                                  setState(() => _selected = item.group);
                                },
                              ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  // 底部关闭按钮（弹窗无系统红叉之外的自绘出口）。
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
                    child: prism.TextButton.icon(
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
                    // 左列导航已标明分组，右栏不再重复分组标题（desc 保留）。
                    showSectionTitle: false,
                    onSave: (update) async {
                      final next = update(settings);
                      logSettingsChange(settings, next);
                      try {
                        await ref.read(settingsRepositoryProvider).save(next);
                      } catch (error, stackTrace) {
                        EchoLog.error('配置', '设置弹窗保存失败', error, stackTrace);
                        rethrow;
                      }
                    },
                    onSaveFeishuSecret: (value) async {
                      EchoLog.debug('配置', '飞书 App Secret 已更新（长度 ${value.length}，不记明文）');
                      // 飞书 App Secret 写 llm.json 根字段（读取侧
                      // DynamicSummaryPublisher 只认它，SecretStore 已废弃）。
                      final repo = ref.read(llmConfigRepositoryProvider);
                      final config = await repo.load();
                      await repo.save(config.copyWith(feishuAppSecret: value));
                    },
                    onOpenModels: _openModels,
                    onReplayOnboarding: () async {
                      EchoLog.info('界面', '设置弹窗点击「重看引导」');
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
    _SectionItem(SettingsGroupId.privacy, LucideIcons.lock, l10n.sectionPrivacy),
    _SectionItem(SettingsGroupId.logging, LucideIcons.scrollText, l10n.sectionLogging),
    _SectionItem(SettingsGroupId.about, LucideIcons.info, l10n.sectionAbout),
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
    final scheme = prism.ColorScheme.of(context);
    // 未选中透明（本文件不 import material，Colors 不在 widgets 导出；
    // 自绘件透明底，UI.md §3.2 例外）。
    final background = selected ? scheme.surface : const Color(0x00000000);
    final fg = selected ? scheme.onSurface : scheme.onSurfaceVariant;
    final iconColor = selected ? scheme.primary : fg;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: prism.PressSurface(
          fill: background,
          shape: prism.AppShape.all(prism.AppCorner.sm),
          look: prism.PressLook.tint,
          onPressed: onTap,
          minimum: const BoxConstraints(minHeight: 40),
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
                    style: prism.AppTextStyle.footnote
                        .of(context)
                        .copyWith(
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
    );
  }
}

final class _SectionItem {
  const _SectionItem(this.group, this.icon, this.label);

  final SettingsGroupId group;
  final IconData icon;
  final String label;
}
