/// 设置页（Android / 窄屏全屏形态）：录音、总结说明（只在点击时生成的隐私
/// 承诺）、术语表、大模型接口（供应商域管理）、飞书、存储、模型下载、语言
/// 与隐私说明。所有修改立即调用 SettingsRepository.save。
///
/// 分组内容与桌面设置弹窗共用同一批构建函数（settings_sections.dart）——
/// 这里只负责全屏版式（双列 + 通栏隐私）与「已保存」反馈；桌面宽屏走
/// settings_dialog.dart 的弹窗形态。
///
/// 环 9 起全 Prism（TECH §3.6）：页面壳 = SafeArea + 页面标题（衬线，与
/// 今天/归置/搜索页同构）；分组行全部走 settings_sections.dart 的 Prism
/// 形态；加载态 = `prism.ActivityIndicator`。「已保存」轻提示（环 10 起）
/// 走顶部 `BannerHost`（info 中性级，UI.md §2.2a）。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../../l10n/app_localizations.dart';
import '../../models/models_page.dart';
import '../../providers/providers.dart';
import '../../theme/theme.dart';
import '../../widgets/page_layout.dart';
import 'settings_sections.dart';

/// 设置页。
final class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsAsync = ref.watch(settingsProvider);
    ref.listen(settingsProvider, (_, next) {
      if (next.hasError) {
        EchoLog.error('页面', '设置页读取设置失败', next.error, next.stackTrace);
      }
    });
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);

    // 环 10 起无 Scaffold 壳（旧 SnackBar「已保存」宿主已随 Banner 步退役，
    // 与搜索页同构：页面壳 = SafeArea + PageFrame）。
    return SafeArea(
      child: PageFrame(
        child: PagePadding(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 页面标题（原型 .screen-head h2）：衬线页面级显式样式
              // （UI.md §2.3，与今天/归置/搜索页一致）。桌面（侧栏可见）
              // 不渲染：设置走弹窗、且侧栏已标明当前页，标题只属窄屏（C6）。
              if (prism.ViewScope.isMobileOf(context)) ...[
                Text(
                  l10n.tabSettings,
                  style: TextStyle(
                    fontFamily: EchoFonts.serif,
                    fontFamilyFallback: EchoFonts.serifFallback,
                    fontSize: 22,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 16),
              ],
              Expanded(
                child: settingsAsync.when(
                  loading: () => Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: prism.ActivityIndicator(size: 24, semanticLabel: l10n.loading),
                    ),
                  ),
                  error: (error, _) => Center(
                    child: Text(
                      '${l10n.loadFailed}: $error',
                      style: prism.AppTextStyle.body.of(context).copyWith(color: scheme.error),
                    ),
                  ),
                  data: (settings) => _SettingsForm(settings: settings),
                ),
              ),
            ],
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
    // 类目下只有一个可入列的分组时不必空出半列（「数据与隐私」的存储、
    // 「关于」）：直接整行渲染，隐私流向图仍由调用方单独通栏。
    if (left.isEmpty) return Column(children: right);
    if (right.isEmpty) return Column(children: left);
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

/// 类目标题（5 个主题）：小号 caption，只做视觉收拢，不是可点项。
/// 与桌面弹窗左列同一份 [settingsCategories] 顺序与文案。
final class _SettingsCategoryHeader extends StatelessWidget {
  const _SettingsCategoryHeader({required this.category, required this.label});

  final SettingsCategoryId category;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = prism.ColorScheme.of(context);
    return Padding(
      key: Key('settings-group-${category.name}'),
      padding: const EdgeInsets.only(top: 20),
      child: Text(
        label,
        style: prism.AppTextStyle.caption1.of(context).copyWith(color: scheme.onSurfaceVariant),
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
  @override
  void initState() {
    super.initState();
    EchoLog.debug('页面', '进入「设置」页表单');
  }

  @override
  void dispose() {
    EchoLog.debug('页面', '离开「设置」页表单');
    super.dispose();
  }

  Future<void> _save(AppSettings Function(AppSettings) update) async {
    final settings = update(widget.settings);
    logSettingsChange(widget.settings, settings);
    try {
      await ref.read(settingsRepositoryProvider).save(settings);
    } catch (error, stackTrace) {
      EchoLog.error('配置', '设置保存失败', error, stackTrace);
      rethrow;
    }
  }

  /// 飞书 App Secret：写 llm.json 根字段 feishuAppSecret（与读取侧
  /// DynamicSummaryPublisher 同源；SecretStore 的飞书键已随 v5 迁移废弃）。
  Future<void> _saveFeishuSecret(String value) async {
    EchoLog.debug('配置', '飞书 App Secret 已更新（长度 ${value.length}，不记明文）');
    final repo = ref.read(llmConfigRepositoryProvider);
    final config = await repo.load();
    await repo.save(config.copyWith(feishuAppSecret: value));
  }

  /// 保存成功提示（不跨 async gap 使用 BuildContext）：顶部 Banner，
  /// 成功一律 info 中性级（UI.md §2.2a）。
  void _showSaved() {
    final l10n = AppLocalizations.of(context)!;
    prism.BannerHost.maybeOf(context)?.show(l10n.settingsSaved, level: prism.BannerLevel.info);
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.settings;

    Widget section(SettingsGroupId id) => buildSettingsSection(
      context,
      ref: ref,
      settings: settings,
      groupId: id,
      onSave: (update) => _save(update).then((_) {
        if (mounted) _showSaved();
      }),
      onSaveFeishuSecret: _saveFeishuSecret,
      onOpenModels: () {
        EchoLog.info('界面', '设置页打开「本机语音模型」页');
        Navigator.of(context).push(prism.CardPageRoute<void>(builder: (_) => const ModelsPage()));
      },
      onReplayOnboarding: () async {
        EchoLog.info('界面', '设置页点击「重看引导」');
        final settings = await ref.read(settingsRepositoryProvider).load();
        await ref.read(settingsRepositoryProvider).save(settings.copyWith(onboardingDone: false));
      },
    );

    final l10n = AppLocalizations.of(context)!;

    // 通栏分组：隐私流向图三节点横排需要整行宽度，放进半列只能纵向堆叠或
    // 横向裁切，隐私承诺不该被折起来看。
    const fullWidthGroups = {SettingsGroupId.privacy};

    Widget categoryBody(SettingsCategory category) {
      final columnGroups = category.groups.where((g) => !fullWidthGroups.contains(g)).toList();
      // 每个类目内部左右分列（宽屏），窄屏由 _SettingsColumns 自己塌成单列。
      final split = (columnGroups.length + 1) ~/ 2;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SettingsColumns(
            left: [for (final group in columnGroups.take(split)) section(group)],
            right: [for (final group in columnGroups.skip(split)) section(group)],
          ),
          for (final group in category.groups.where(fullWidthGroups.contains)) section(group),
        ],
      );
    }

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        for (final category in settingsCategories) ...[
          _SettingsCategoryHeader(
            category: category.id,
            label: settingsCategoryLabel(l10n, category.id),
          ),
          categoryBody(category),
        ],
        const SizedBox(height: 32),
      ],
    );
  }
}
