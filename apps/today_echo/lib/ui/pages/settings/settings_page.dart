/// 设置页（Android / 窄屏全屏形态）：录音、总结说明（只在点击时生成的隐私
/// 承诺）、术语表、大模型接口（供应商域管理）、飞书、存储、模型下载、语言
/// 与隐私说明。所有修改立即调用 SettingsRepository.save。
///
/// 分组内容与桌面设置弹窗共用同一批构建函数（settings_sections.dart）——
/// 这里只负责全屏版式（双列 + 通栏隐私）与「已保存」反馈；桌面宽屏走
/// settings_dialog.dart 的弹窗形态。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers/providers.dart';
import '../../widgets/page_layout.dart';
import 'settings_sections.dart';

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

  /// 飞书 App Secret：写 llm.json 根字段 feishuAppSecret（与读取侧
  /// DynamicSummaryPublisher 同源；SecretStore 的飞书键已随 v5 迁移废弃）。
  Future<void> _saveFeishuSecret(String value) async {
    final repo = ref.read(llmConfigRepositoryProvider);
    final config = await repo.load();
    await repo.save(config.copyWith(feishuAppSecret: value));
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
      onOpenModels: () => context.push('/models'),
      onReplayOnboarding: () async {
        final settings = await ref.read(settingsRepositoryProvider).load();
        await ref.read(settingsRepositoryProvider).save(settings.copyWith(onboardingDone: false));
      },
    );

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _SettingsColumns(
          left: [
            section(SettingsGroupId.recording),
            section(SettingsGroupId.summary),
            section(SettingsGroupId.glossary),
            section(SettingsGroupId.llm),
            section(SettingsGroupId.asrRemote),
          ],
          right: [
            section(SettingsGroupId.feishu),
            section(SettingsGroupId.storage),
            section(SettingsGroupId.model),
            section(SettingsGroupId.appearance),
            section(SettingsGroupId.language),
          ],
        ),
        // 隐私说明通栏：隐私流向图三节点横排需要整行宽度，放进半列只能纵向
        // 堆叠或横向裁切，隐私承诺不该被折起来看。
        section(SettingsGroupId.privacy),
        const SizedBox(height: 32),
      ],
    );
  }
}
