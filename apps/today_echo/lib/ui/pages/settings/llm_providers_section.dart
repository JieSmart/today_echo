/// 「大模型接口」分组：LLM 供应商域的管理 UI。
///
/// 结构：分组描边块内是——指派区（总结 / 判定两行选择器，跨供应商聚合）+
/// 供应商列表（名称 + 协议徽标 + 启用开关 + chevron）+ 添加按钮；点行进入
/// 详情二级视图（本组件内部状态切换，不走路由），详情里编辑名称 / 协议 /
/// 地址 / 密钥（掩码回显）、测试连接、拉取模型、模型列表增删改、删除供应商。
///
/// 配置经 [LlmConfigRepository] 读写（save 原子落盘 + watch 流回推）；客户端
/// 动作（测试连接 / 拉模型）走装配层注入的 [ConnectionTester] /
/// [ModelListFetcher]（echo_summary 的 LlmModelCatalog）。隐私红线：密钥
/// 掩码回显，绝不整段明文示人；保存仍是明文落本机 llm.json（数据层职责）。
///
/// 环 9 起全 Prism（TECH §3.6）：供应商行 / 指派行 / 密钥行 / 模型行 =
/// `prism.ListRow` 插槽（旧 SplitRow 消费点退役）；开关 = `prism.Switch`；
/// 协议分段 = `prism.SegmentedControl`；指派选择器 = `PopupAnchor` +
/// `PopupMenu` 自组（同 UI.md §4.4 下拉口径）；密钥 = `prism.SecretTextFormField`
/// （自带显隐切换）；动作忙态 = `prism.ActivityIndicator`。删除供应商确认
/// 弹窗（环 10 起）= `showFloatingDialog` + `AlertDialog`，危险按钮 style
/// 传明暗配对 dangerInk/danger 显式色。
library;

import 'dart:math';

import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart' show LlmConfigRepository;
import 'package:echo_summary/echo_summary.dart' show LlmModelCatalog;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:prism_ui/icons/icons.dart' as icons;
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../../l10n/app_localizations.dart';
import '../../providers/providers.dart';
import '../../theme/theme.dart';
import 'settings_widgets.dart';

/// 客户端动作注入：测试连接与拉模型（生产 = LlmModelCatalog，测试可换 fake）。
typedef LlmClientActions = ({ConnectionTester tester, ModelListFetcher fetcher});

/// 默认客户端动作：echo_summary 的 LlmModelCatalog（双协议实现）。
final LlmClientActions defaultLlmClientActions = (
  tester: LlmModelCatalog(),
  fetcher: LlmModelCatalog(),
);

/// 「大模型接口」分组本体。
final class LlmProvidersSection extends ConsumerStatefulWidget {
  const LlmProvidersSection({
    super.key,
    this.clientActions,
    required this.onOpenModels,
    this.showTitle = true,
  });

  /// 客户端动作（测试连接 / 拉模型）；null = 用默认 [defaultLlmClientActions]
  ///（构造函数初始化列表不能引用非 const 值，放到 [LlmProvidersSectionState] 取）。
  final LlmClientActions? clientActions;

  /// 「本机语音模型」入口动作：全屏页 push '/models'；桌面弹窗先关弹窗再 push。
  final VoidCallback onOpenModels;

  /// 是否渲染分组标题（桌面弹窗右栏为 false：左列导航已标明分组）。
  final bool showTitle;

  @override
  ConsumerState<LlmProvidersSection> createState() => LlmProvidersSectionState();
}

final class LlmProvidersSectionState extends ConsumerState<LlmProvidersSection> {
  /// 当前打开详情的供应商 id；空 = 列表态。
  String? _openProviderId;

  LlmClientActions get _clientActions =>
      widget.clientActions ?? ref.watch(llmClientActionsProvider) ?? defaultLlmClientActions;

  LlmConfigRepository get _repo => ref.read(llmConfigRepositoryProvider);

  /// 读当前配置（watch 流的当前值或即时 load）。
  LlmConfigFile _currentConfig(AsyncValue<LlmConfigFile> async) =>
      async.value ?? const LlmConfigFile.empty();

  Future<void> _saveConfig(LlmConfigFile file) => _repo.save(file);

  // ---------------------------------------------------------------------------
  // 供应商增删改。
  // ---------------------------------------------------------------------------

  Future<void> _addProvider(LlmConfigFile file) async {
    // uuid 不引新依赖：微秒时间戳全量 + 轻量随机后缀（毫秒粒度 + 3 位尾数
    // 会在同一毫秒内连点两次「添加」时撞 id）。
    final now = DateTime.now();
    final id =
        'p-${now.microsecondsSinceEpoch.toStringAsFixed(0)}-'
        '${Random().nextInt(1 << 32).toRadixString(16).padLeft(8, '0')}';
    final updated = file.copyWith(
      providers: [
        ...file.providers,
        LlmProviderConfig(id: id),
      ],
    );
    await _saveConfig(updated);
    if (mounted) {
      setState(() => _openProviderId = id);
    }
    EchoLog.info('配置', '添加大模型供应商（$id）');
  }

  Future<void> _updateProvider(LlmConfigFile file, LlmProviderConfig provider) async {
    final previous = file.providerById(provider.id);
    final enabledChange = previous != null && previous.enabled != provider.enabled
        ? '，启用 ${previous.enabled}→${provider.enabled}'
        : '';
    EchoLog.debug(
      '配置',
      '保存大模型供应商（${provider.id}，协议=${provider.protocol.name}，'
          '启用=${provider.enabled}，模型=${provider.models.length} 个，'
          '地址=${echoLogOrigin(provider.baseUrl)}，'
          '密钥=${provider.apiKey.isEmpty ? '空' : '已填'}）$enabledChange',
    );
    final providers = [
      for (final p in file.providers)
        if (p.id == provider.id) provider else p,
    ];
    await _saveConfig(file.copyWith(providers: providers));
  }

  Future<void> _deleteProvider(LlmConfigFile file, LlmProviderConfig provider) async {
    final l10n = AppLocalizations.of(context)!;
    final name = provider.name.isNotEmpty ? provider.name : _hostOf(provider.baseUrl);
    final dark = prism.Theme.brightnessOf(context) == Brightness.dark;
    final dangerFg = dark ? EchoColors.danger : EchoColors.dangerInk;
    final confirmed = await prism.showFloatingDialog<bool>(
      context: context,
      child: prism.AlertDialog(
        title: l10n.llmDeleteProviderConfirmTitle,
        actions: [
          prism.TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          // 删除供应商是危险动作：style 传 dangerInk 显式色（UI.md §2.2a，
          // 不用 AlertDialog(destructive: true) 库 iOS 红）。
          prism.TextButton(
            key: const Key('llm-delete-provider-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            style: prism.ButtonStyle.from(foregroundColor: dangerFg),
            child: Text(l10n.delete),
          ),
        ],
        child: Text(l10n.llmDeleteProviderConfirmBody(name.isEmpty ? '-' : name)),
      ),
    );
    if (confirmed != true) {
      return;
    }
    // 被删供应商若被指派，指派清空（留悬空 id 会让判定/总结悄悄失败）。
    var assignments = file.assignments;
    if (assignments.summaryProviderId == provider.id) {
      assignments = assignments.copyWith(summaryProviderId: '', summaryModelId: '');
    }
    if (assignments.judgeProviderId == provider.id) {
      assignments = assignments.copyWith(judgeProviderId: '', judgeModelId: '');
    }
    await _saveConfig(
      file.copyWith(
        providers: [
          for (final p in file.providers)
            if (p.id != provider.id) p,
        ],
        assignments: assignments,
      ),
    );
    if (mounted) {
      setState(() => _openProviderId = null);
    }
    EchoLog.info('配置', '删除大模型供应商（${provider.id}）');
  }

  Future<void> _assign({
    required LlmConfigFile file,
    required bool summary,
    required String providerId,
    required String modelId,
  }) async {
    EchoLog.debug(
      '配置',
      '指派${summary ? '总结' : '判定'}模型：供应商=$providerId 模型=${modelId.isEmpty ? '未指派' : modelId}',
    );
    final assignments = summary
        ? file.assignments.copyWith(summaryProviderId: providerId, summaryModelId: modelId)
        : file.assignments.copyWith(judgeProviderId: providerId, judgeModelId: modelId);
    await _saveConfig(file.copyWith(assignments: assignments));
  }

  // ---------------------------------------------------------------------------
  // 构建。
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final configAsync = ref.watch(_llmConfigStreamProvider);
    final file = _currentConfig(configAsync);

    return Builder(
      builder: (context) {
        final openId = _openProviderId;
        final openProvider = openId == null ? null : file.providerById(openId);
        if (openProvider != null) {
          return _ProviderDetail(
            file: file,
            provider: openProvider,
            clientActions: _clientActions,
            showTitle: widget.showTitle,
            onBack: () {
              EchoLog.debug('界面', '大模型供应商详情返回列表');
              setState(() => _openProviderId = null);
            },
            onUpdate: (p) => _updateProvider(file, p),
            onDelete: () => _deleteProvider(file, openProvider),
          );
        }
        return _ProviderList(
          file: file,
          clientActions: _clientActions,
          showTitle: widget.showTitle,
          onAdd: () => _addProvider(file),
          onOpen: (id) {
            EchoLog.info('界面', '打开大模型供应商详情（$id）');
            setState(() => _openProviderId = id);
          },
          onToggle: (provider, enabled) =>
              _updateProvider(file, provider.copyWith(enabled: enabled)),
          onAssign: ({required summary, required providerId, required modelId}) =>
              _assign(file: file, summary: summary, providerId: providerId, modelId: modelId),
          onOpenModels: widget.onOpenModels,
        );
      },
    );
  }
}

/// LLM 配置的 watch 流 provider（本文件私有：先当前值后变更，语义同仓储）。
final _llmConfigStreamProvider = StreamProvider<LlmConfigFile>((ref) {
  final repo = ref.watch(llmConfigRepositoryProvider);
  return repo.watch();
});

String _hostOf(String baseUrl) => Uri.tryParse(baseUrl.trim())?.host ?? '';

/// 供应商显示名：名称为空时回落 host（host 也空给占位）。
String providerDisplayName(LlmProviderConfig provider) {
  if (provider.name.trim().isNotEmpty) {
    return provider.name.trim();
  }
  final host = _hostOf(provider.baseUrl);
  return host.isNotEmpty ? host : '—';
}

// ---------------------------------------------------------------------------
// 列表态：指派区 + 供应商列表 + 添加按钮。
// ---------------------------------------------------------------------------

final class _ProviderList extends ConsumerWidget {
  const _ProviderList({
    required this.file,
    required this.clientActions,
    required this.showTitle,
    required this.onAdd,
    required this.onOpen,
    required this.onToggle,
    required this.onAssign,
    required this.onOpenModels,
  });

  final LlmConfigFile file;
  final LlmClientActions clientActions;

  /// 是否渲染分组标题（桌面弹窗右栏为 false）。
  final bool showTitle;
  final Future<void> Function() onAdd;
  final ValueChanged<String> onOpen;
  final Future<void> Function(LlmProviderConfig provider, bool enabled) onToggle;
  final Future<void> Function({
    required bool summary,
    required String providerId,
    required String modelId,
  })
  onAssign;

  /// 「本机语音模型」入口动作（桌面弹窗先关弹窗再 push；全屏页直接 push）。
  final VoidCallback onOpenModels;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);

    return SettingsSection(
      title: l10n.sectionLlm,
      desc: l10n.llmProviderSectionDesc,
      showTitle: showTitle,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _AssignRow(
                file: file,
                label: l10n.llmAssignSummary,
                providerId: file.assignments.summaryProviderId,
                modelId: file.assignments.summaryModelId,
                assignKey: const Key('llm-assign-summary'),
                onAssign: ({required providerId, required modelId}) =>
                    onAssign(summary: true, providerId: providerId, modelId: modelId),
              ),
              const SizedBox(height: 10),
              _AssignRow(
                file: file,
                label: l10n.llmAssignJudge,
                providerId: file.assignments.judgeProviderId,
                modelId: file.assignments.judgeModelId,
                assignKey: const Key('llm-assign-judge'),
                onAssign: ({required providerId, required modelId}) =>
                    onAssign(summary: false, providerId: providerId, modelId: modelId),
              ),
            ],
          ),
        ),
        if (file.providers.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
            child: Text(
              l10n.llmProviderEmpty,
              key: const Key('llm-provider-empty'),
              style: prism.AppTextStyle.body
                  .of(context)
                  .copyWith(color: scheme.onSurfaceVariant, height: 1.5),
            ),
          )
        else
          Column(
            children: [
              for (final (index, provider) in file.providers.indexed)
                _ProviderRow(
                  provider: provider,
                  isLast: index == file.providers.length - 1,
                  onOpen: () => onOpen(provider.id),
                  onToggle: (enabled) => onToggle(provider, enabled),
                ),
            ],
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              prism.OutlinedButton.icon(
                key: const Key('llm-add-provider'),
                onPressed: () => onAdd(),
                icon: const Icon(LucideIcons.plus, size: 16),
                label: Text(l10n.llmAddProvider),
              ),
              const SizedBox(height: 8),
              // 本机语音模型入口：与供应商管理同在「大模型接口」组（本机模型
              // 与云端大模型是两件事，但都属「模型配置」语义）。
              prism.TextButton.icon(
                key: const Key('llm-open-models'),
                onPressed: onOpenModels,
                icon: const Icon(LucideIcons.audioWaveform, size: 15),
                label: Text(l10n.modelsTitle),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 供应商列表行：名称（空名显示 host）+ 协议徽标 + 启用开关 + chevron。
final class _ProviderRow extends StatelessWidget {
  const _ProviderRow({
    required this.provider,
    required this.isLast,
    required this.onOpen,
    required this.onToggle,
  });

  final LlmProviderConfig provider;
  final bool isLast;
  final VoidCallback onOpen;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    final row = Column(
      children: [
        prism.ListRow(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      providerDisplayName(provider),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: prism.AppTextStyle.body.of(context, emphasized: true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _ProtocolBadge(protocol: provider.protocol),
                ],
              ),
              if (!provider.enabled)
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Text(
                    l10n.llmEnabledTag,
                    style: prism.AppTextStyle.caption1
                        .of(context)
                        .copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
            ],
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              prism.Switch(
                key: Key('llm-provider-enabled-${provider.id}'),
                value: provider.enabled,
                // semanticLabel 必填（UI.md §4.4，读屏）。
                semanticLabel: l10n.llmProviderEnabled,
                onChanged: onToggle,
              ),
              const SizedBox(width: 4),
              Icon(LucideIcons.chevronRight, size: 16, color: scheme.onSurfaceVariant),
            ],
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
        ),
        if (!isLast) prism.Divider(height: 1, thickness: 1),
      ],
    );
    // 整行按压进详情（开关自带按压，行级按压不与之冲突）。
    return prism.PressRegion(
      key: Key('llm-provider-${provider.id}'),
      onTap: onOpen,
      shape: prism.AppShape.all(prism.AppCorner.none),
      overlay: prism.PressRegion.pressOverlay,
      child: row,
    );
  }
}

/// 协议徽标：小号描边胶囊（anthropic / openaiCompatible）。
final class _ProtocolBadge extends StatelessWidget {
  const _ProtocolBadge({required this.protocol});

  final LlmProtocol protocol;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    final label = protocol == LlmProtocol.anthropic
        ? l10n.llmProtocolAnthropic
        : l10n.llmProtocolOpenAi;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      constraints: const BoxConstraints(minHeight: 18),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Text(
        label,
        style: prism.AppTextStyle.caption2
            .of(context)
            .copyWith(color: scheme.onSurfaceVariant, height: 1.1),
      ),
    );
  }
}

/// 指派行：左 label + 右选择器（弹菜单选「供应商 · 模型」）。
final class _AssignRow extends StatelessWidget {
  const _AssignRow({
    required this.file,
    required this.label,
    required this.providerId,
    required this.modelId,
    required this.assignKey,
    required this.onAssign,
  });

  final LlmConfigFile file;
  final String label;
  final String providerId;
  final String modelId;
  final Key assignKey;
  final Future<void> Function({required String providerId, required String modelId}) onAssign;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);

    // 聚合所有启用供应商的模型（显示「供应商 · 模型名」）。
    final options = <_AssignOption>[
      for (final provider in file.providers)
        if (provider.enabled)
          for (final model in provider.models)
            _AssignOption(
              providerId: provider.id,
              modelId: model.id,
              label:
                  '${providerDisplayName(provider)} · ${model.displayName.isNotEmpty ? model.displayName : model.id}',
            ),
    ];
    final current = options
        .where((o) => o.providerId == providerId && o.modelId == modelId)
        .firstOrNull;
    final selectedLabel =
        current?.label ??
        (providerId.isEmpty
            ? l10n.llmAssignNone
            : '${_assignedLabelFallback()}${l10n.llmAssignDisabledProvider}');

    return prism.ListRow(
      title: Text(label, style: prism.AppTextStyle.body.of(context, emphasized: true)),
      trailing: prism.PopupAnchor(
        targetBuilder: (open) => DropdownAnchor(
          key: assignKey,
          onTap: options.isEmpty ? () {} : open,
          // 值文本 Flexible：窄宽 / 大字号下省略而非溢出（M8 口径）。
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  selectedLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: prism.AppTextStyle.footnote
                      .of(context)
                      .copyWith(
                        color: current == null ? scheme.onSurfaceVariant : scheme.onSurface,
                      ),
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
                checked: option == current,
                onPressed: () => onAssign(providerId: option.providerId, modelId: option.modelId),
              ),
          ],
        ),
      ),
    );
  }

  /// 指派了但选项里找不到（供应商停用 / 模型被删）：显示「未指派」之外还要
  /// 让用户知道有旧指派——这里给「已失效」观感：返回空串交给后缀标注。
  String _assignedLabelFallback() => '';
}

/// 一个可指派的「供应商 · 模型」选项。
final class _AssignOption {
  const _AssignOption({required this.providerId, required this.modelId, required this.label});

  final String providerId;
  final String modelId;
  final String label;
}

// ---------------------------------------------------------------------------
// 详情态：编辑 + 测试连接 + 拉模型 + 模型列表 + 删除。
// ---------------------------------------------------------------------------

final class _ProviderDetail extends ConsumerStatefulWidget {
  const _ProviderDetail({
    required this.file,
    required this.provider,
    required this.clientActions,
    required this.showTitle,
    required this.onBack,
    required this.onUpdate,
    required this.onDelete,
  });

  final LlmConfigFile file;
  final LlmProviderConfig provider;
  final LlmClientActions clientActions;

  /// 是否渲染分组标题（桌面弹窗右栏为 false）。
  final bool showTitle;
  final VoidCallback onBack;
  final Future<void> Function(LlmProviderConfig provider) onUpdate;
  final Future<void> Function() onDelete;

  @override
  ConsumerState<_ProviderDetail> createState() => _ProviderDetailState();
}

final class _ProviderDetailState extends ConsumerState<_ProviderDetail> {
  /// 进行中的动作（测试连接 / 拉模型互斥，同时只跑一个）。
  _BusyAction? _busy;

  /// 测试连接的结果文案（成功 / 失败人话）；null = 无。
  String? _testResult;

  /// 拉模型的结果文案。
  String? _fetchResult;

  /// 结果是否失败（失败红色、成功青瓷）。
  bool _resultIsError = false;

  /// 密钥输入（SecretTextFormField：掩码回显 + 自带显隐切换）。
  final TextEditingController _keyController = TextEditingController();
  final FocusNode _keyFocus = FocusNode();

  bool get _busyNow => _busy != null;

  @override
  void initState() {
    super.initState();
    _keyController.text = widget.provider.apiKey;
    // 失焦提交（与 InlineTextField 同语义）：只有内容偏离已存值才写回，
    // 避免「点进又点出」把密钥清空。
    _keyFocus.addListener(() {
      if (!_keyFocus.hasFocus && _keyController.text != widget.provider.apiKey) {
        _update(widget.provider.copyWith(apiKey: _keyController.text.trim()));
      }
    });
  }

  @override
  void didUpdateWidget(covariant _ProviderDetail oldWidget) {
    super.didUpdateWidget(oldWidget);
    // provider 流更新（如失焦写回后重推）时同步 controller——未聚焦才灌
    // （聚焦中是用户正在输入的内容，不覆盖）。
    if (widget.provider.apiKey != oldWidget.provider.apiKey && !_keyFocus.hasFocus) {
      _keyController.text = widget.provider.apiKey;
    }
  }

  @override
  void dispose() {
    _keyController.dispose();
    _keyFocus.dispose();
    super.dispose();
  }

  Future<void> _update(LlmProviderConfig provider) => widget.onUpdate(provider);

  /// 已填 baseUrl + key + 选一个模型才允许测试连接。
  bool get _canTest =>
      widget.provider.baseUrl.trim().isNotEmpty &&
      widget.provider.apiKey.trim().isNotEmpty &&
      widget.provider.models.isNotEmpty;

  Future<void> _testConnection() async {
    final l10n = AppLocalizations.of(context)!;
    if (!_canTest) {
      setState(() {
        _resultIsError = true;
        _testResult = l10n.llmTestNeedFields;
        _fetchResult = null;
      });
      return;
    }
    setState(() {
      _busy = _BusyAction.test;
      _testResult = null;
      _fetchResult = null;
    });
    EchoLog.info('界面', '大模型供应商测试连接（${widget.provider.id}）');
    try {
      await widget.clientActions.tester.testConnection(
        baseUrl: widget.provider.baseUrl.trim(),
        apiKey: widget.provider.apiKey.trim(),
        protocol: widget.provider.protocol,
        modelId: widget.provider.models.first.id,
      );
      if (mounted) {
        setState(() {
          _busy = null;
          _resultIsError = false;
          _testResult = l10n.llmTestOk;
        });
      }
      echoLog('配置', '连接测试通过（${widget.provider.id}）');
    } on LlmConnectionException catch (error) {
      if (mounted) {
        setState(() {
          _busy = null;
          _resultIsError = true;
          _testResult = error.message;
        });
      }
      EchoLog.error('配置', '连接测试失败（${widget.provider.id}）', error, StackTrace.current);
    }
  }

  Future<void> _fetchModels() async {
    final l10n = AppLocalizations.of(context)!;
    if (widget.provider.baseUrl.trim().isEmpty || widget.provider.apiKey.trim().isEmpty) {
      setState(() {
        _resultIsError = true;
        _fetchResult = l10n.llmTestNeedFields;
        _testResult = null;
      });
      return;
    }
    setState(() {
      _busy = _BusyAction.fetch;
      _testResult = null;
      _fetchResult = null;
    });
    try {
      final fetched = await widget.clientActions.fetcher.fetchModels(
        baseUrl: widget.provider.baseUrl.trim(),
        apiKey: widget.provider.apiKey.trim(),
        protocol: widget.provider.protocol,
      );
      // 与现有列表按 id 合并去重（远端条目覆盖同 id 的本地显示名）。
      final existing = {for (final m in widget.provider.models) m.id: m};
      for (final m in fetched) {
        existing[m.id] = m;
      }
      final merged = existing.values.toList();
      await _update(widget.provider.copyWith(models: merged));
      if (mounted) {
        setState(() {
          _busy = null;
          _resultIsError = false;
          _fetchResult = l10n.llmFetchOk(fetched.length);
        });
      }
      EchoLog.info('配置', '拉取模型列表成功（${widget.provider.id}，${fetched.length} 个）');
    } on LlmConnectionException catch (error) {
      if (mounted) {
        setState(() {
          _busy = null;
          _resultIsError = true;
          _fetchResult = error.message;
        });
      }
      EchoLog.error('配置', '拉取模型列表失败（${widget.provider.id}）', error, StackTrace.current);
    }
  }

  Future<void> _addModel() async {
    final l10n = AppLocalizations.of(context)!;
    final id = await showEchoInputDialog(
      context,
      title: l10n.llmAddModel,
      hint: l10n.llmModelIdHint,
      inputKey: const Key('llm-model-id-input'),
    );
    if (id == null || id.isEmpty) {
      return;
    }
    if (widget.provider.models.any((m) => m.id == id)) {
      return; // 同 id 已存在：不重复添加。
    }
    EchoLog.info('配置', '手动添加模型（${widget.provider.id} / ${id.length} 字 id）');
    await _update(
      widget.provider.copyWith(
        models: [
          ...widget.provider.models,
          LlmModelEntry(id: id),
        ],
      ),
    );
  }

  Future<void> _editModel(LlmModelEntry model) async {
    final l10n = AppLocalizations.of(context)!;
    final displayName = await showEchoInputDialog(
      context,
      title: model.id,
      hint: l10n.llmModelNameHint,
      initial: model.displayName,
      inputKey: const Key('llm-model-name-input'),
    );
    if (displayName == null) {
      return;
    }
    EchoLog.info('配置', '编辑模型显示名（${widget.provider.id} / ${model.id}）');
    await _update(
      widget.provider.copyWith(
        models: [
          for (final m in widget.provider.models)
            if (m.id == model.id) m.copyWith(displayName: displayName.trim()) else m,
        ],
      ),
    );
  }

  /// 删除模型：同步清掉指向该模型的总结 / 判定指派——模型被删后旧指派
  /// 变悬空，判定与总结会悄悄失败（与删供应商清指派同一语义）。指派按
  /// 「供应商 id + 模型 id」成对匹配，其他供应商的同名模型不受影响。
  Future<void> _deleteModel(LlmModelEntry model) async {
    EchoLog.info('配置', '删除模型（${widget.provider.id} / ${model.id}）');
    final file = await ref.read(llmConfigRepositoryProvider).load();
    var assignments = file.assignments;
    if (assignments.summaryProviderId == widget.provider.id &&
        assignments.summaryModelId == model.id) {
      assignments = assignments.copyWith(summaryModelId: '');
    }
    if (assignments.judgeProviderId == widget.provider.id && assignments.judgeModelId == model.id) {
      assignments = assignments.copyWith(judgeModelId: '');
    }
    await ref
        .read(llmConfigRepositoryProvider)
        .save(
          file.copyWith(
            providers: [
              for (final p in file.providers)
                if (p.id == widget.provider.id)
                  p.copyWith(
                    models: [
                      for (final m in p.models)
                        if (m.id != model.id) m,
                    ],
                  )
                else
                  p,
            ],
            assignments: assignments,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    final dark = prism.Theme.brightnessOf(context) == Brightness.dark;
    final provider = widget.provider;

    return SettingsSection(
      title: l10n.sectionLlm,
      desc: l10n.llmProviderSectionDesc,
      showTitle: widget.showTitle,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 18, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: prism.TextButton.icon(
              key: const Key('llm-back-to-list'),
              onPressed: widget.onBack,
              icon: const Icon(LucideIcons.chevronLeft, size: 16),
              label: Text(l10n.llmBackToList),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SettingsRow(
                title: l10n.llmProviderName,
                trailing: InlineTextField(
                  textFieldKey: const Key('llm-provider-name'),
                  label: l10n.llmProviderNameHint,
                  initialValue: provider.name,
                  width: 200,
                  onSubmit: (v) => _update(provider.copyWith(name: v.trim())),
                ),
              ),
              // 分段控件必须包确定宽（设置分组「玻璃档位」「实时字幕引擎」
              // 两行同款处理）：SegmentedControl 的 intrinsic 宽极小（内部
              // Stack + Row(全 Expanded)，tight flex 子在 intrinsic 测量里
              // 贡献近 0），裸放 ListRow trailing 槽会被误判为小控件、按
              // 宽松约束布局 → 撑满整行、标题拿 0 宽。SizedBox 给确定宽
              // 300：两段标签「Anthropic」「OpenAI 兼容 / OpenAI
              // compatible」较长，1× 字号下不省略（textScaler 放大后允许
              // 省略但不溢出）。prism_ui 6c47901 行为，上游修复后可撤。
              SettingsRow(
                title: l10n.llmProtocol,
                trailing: SizedBox(
                  width: 300,
                  child: prism.SegmentedControl<LlmProtocol>(
                    segments: [
                      (LlmProtocol.anthropic, l10n.llmProtocolAnthropic),
                      (LlmProtocol.openaiCompatible, l10n.llmProtocolOpenAi),
                    ],
                    value: provider.protocol,
                    onChanged: (v) => _update(provider.copyWith(protocol: v)),
                  ),
                ),
              ),
              SettingsRow(
                title: l10n.llmProviderBaseUrl,
                desc: l10n.llmProviderBaseUrlDesc,
                trailing: InlineTextField(
                  textFieldKey: const Key('llm-provider-base-url'),
                  label: l10n.llmProviderBaseUrl,
                  initialValue: provider.baseUrl,
                  width: 200,
                  onSubmit: (v) => _update(provider.copyWith(baseUrl: v.trim())),
                ),
              ),
              _ApiKeyRow(
                provider: provider,
                controller: _keyController,
                focusNode: _keyFocus,
                onSubmit: (v) => _update(provider.copyWith(apiKey: v.trim())),
              ),
              SettingsRow(
                title: l10n.llmProviderEnabled,
                isLast: true,
                trailing: prism.Switch(
                  key: Key('llm-provider-enabled-${provider.id}'),
                  value: provider.enabled,
                  semanticLabel: l10n.llmProviderEnabled,
                  onChanged: (v) => _update(provider.copyWith(enabled: v)),
                ),
              ),
            ],
          ),
        ),
        // 动作行：测试连接 + 拉取模型 + 结果反馈。
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  prism.OutlinedButton.icon(
                    key: const Key('llm-test-connection'),
                    onPressed: _busyNow ? null : _testConnection,
                    icon: _busy == _BusyAction.test
                        ? prism.ActivityIndicator(size: 12, semanticLabel: l10n.loading)
                        : const Icon(LucideIcons.plug, size: 14),
                    label: Text(
                      _busy == _BusyAction.test ? l10n.llmTestRunning : l10n.llmTestConnection,
                    ),
                  ),
                  prism.OutlinedButton.icon(
                    key: const Key('llm-fetch-models'),
                    onPressed: _busyNow ? null : _fetchModels,
                    icon: _busy == _BusyAction.fetch
                        ? prism.ActivityIndicator(size: 12, semanticLabel: l10n.loading)
                        : const Icon(LucideIcons.list, size: 14),
                    label: Text(
                      _busy == _BusyAction.fetch ? l10n.llmFetchRunning : l10n.llmFetchModels,
                    ),
                  ),
                ],
              ),
              if (_testResult != null || _fetchResult != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _testResult ?? _fetchResult!,
                    key: const Key('llm-action-result'),
                    style: prism.AppTextStyle.body
                        .of(context)
                        .copyWith(
                          color: _resultIsError
                              ? scheme.error
                              // 成功 = 青瓷语义显式色（UI.md §2.2a，不走库绿）。
                              : (dark ? EchoColors.jade : EchoColors.jadeDeep),
                          fontSize: 12,
                          height: 1.5,
                        ),
                  ),
                ),
            ],
          ),
        ),
        // 模型列表。
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
          child: Text(
            l10n.llmModelsTitle,
            style: prism.AppTextStyle.subheadline
                .of(context, emphasized: true)
                .copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
          child: _ModelList(
            provider: provider,
            onAdd: _addModel,
            onEdit: _editModel,
            onDelete: _deleteModel,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
          child: Align(
            alignment: Alignment.centerLeft,
            child: prism.OutlinedButton.icon(
              key: const Key('llm-delete-provider'),
              onPressed: () => widget.onDelete(),
              // 危险动作 style 传 dangerInk 前景色（UI.md §2.2a/§4.5，
              // 不用 AlertDialog destructive 库 iOS 红）。
              style: prism.ButtonStyle.from(
                foregroundColor: dark ? EchoColors.danger : EchoColors.dangerInk,
              ),
              icon: const Icon(LucideIcons.trash2, size: 14),
              label: Text(l10n.llmDeleteProvider),
            ),
          ),
        ),
      ],
    );
  }
}

/// 进行中的客户端动作。
enum _BusyAction { test, fetch }

/// API Key 行：SecretTextFormField 掩码回显（默认遮挡，眼睛图标切换明文，
/// 本地化来自 UiLocalizations.showPassword/hidePassword）+ 说明小字
/// （已存密钥显示掩码尾巴，绝不全段示人）。
final class _ApiKeyRow extends StatelessWidget {
  const _ApiKeyRow({
    required this.provider,
    required this.controller,
    required this.focusNode,
    required this.onSubmit,
  });

  final LlmProviderConfig provider;
  final TextEditingController controller;
  final FocusNode focusNode;
  final Future<void> Function(String value) onSubmit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    final hasKey = provider.apiKey.isNotEmpty;

    return Column(
      children: [
        prism.ListRow(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.llmProviderApiKey,
                style: prism.AppTextStyle.body.of(context, emphasized: true),
              ),
              const SizedBox(height: 1),
              Text(
                hasKey
                    ? l10n.llmProviderApiKeyMasked(_maskTail(provider.apiKey))
                    : l10n.llmProviderApiKeyDesc,
                style: prism.AppTextStyle.caption1
                    .of(context)
                    .copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
          trailing: SizedBox(
            width: 150,
            child: prism.SecretTextFormField(
              key: const Key('llm-provider-api-key'),
              controller: controller,
              focusNode: focusNode,
              decoration: prism.InputDecoration(
                isDense: true,
                hintText: l10n.llmProviderApiKey,
                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              ),
              onFieldSubmitted: (v) => onSubmit(v),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        ),
        prism.Divider(height: 1, thickness: 1),
      ],
    );
  }

  /// 掩码尾巴：保留后 4 位；不足 4 位全遮（不泄露长度之外的任何信息）。
  static String _maskTail(String key) {
    final tail = key.length > 4 ? key.substring(key.length - 4) : '';
    return tail;
  }
}

/// 模型列表：displayName（空则 id）+ mono id 小字 + 备注小字 + 删除；
/// 空态引导；「手动添加模型」入口。
final class _ModelList extends StatelessWidget {
  const _ModelList({
    required this.provider,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
  });

  final LlmProviderConfig provider;
  final Future<void> Function() onAdd;
  final Future<void> Function(LlmModelEntry model) onEdit;
  final Future<void> Function(LlmModelEntry model) onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    final models = provider.models;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (models.isEmpty)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                l10n.llmModelsEmpty,
                key: const Key('llm-models-empty'),
                style: prism.AppTextStyle.body
                    .of(context)
                    .copyWith(color: scheme.onSurfaceVariant, height: 1.5),
              ),
            )
          else
            for (final (index, model) in models.indexed)
              _ModelRow(
                model: model,
                isLast: index == models.length - 1,
                onEdit: () => onEdit(model),
                onDelete: () => onDelete(model),
              ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: prism.TextButton.icon(
                key: const Key('llm-add-model'),
                onPressed: () => onAdd(),
                icon: const Icon(LucideIcons.plus, size: 14),
                label: Text(l10n.llmAddModel),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 模型列表行：点行编辑显示名，行尾删除图标。
final class _ModelRow extends StatelessWidget {
  const _ModelRow({
    required this.model,
    required this.isLast,
    required this.onEdit,
    required this.onDelete,
  });

  final LlmModelEntry model;
  final bool isLast;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    final row = Column(
      children: [
        prism.ListRow(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                model.displayName.isNotEmpty ? model.displayName : model.id,
                style: prism.AppTextStyle.body.of(context, emphasized: true),
              ),
              Text(
                model.id,
                style: prism.AppTextStyle.caption2
                    .of(context)
                    .copyWith(
                      color: scheme.onSurfaceVariant,
                      fontFamily: EchoFonts.mono,
                      fontFamilyFallback: EchoFonts.monoFallback,
                    ),
              ),
              if (model.contextLength != null || model.reasoningNote != null)
                Text(
                  [
                    if (model.contextLength != null) l10n.llmModelContext(model.contextLength!),
                    if (model.reasoningNote != null && model.reasoningNote!.isNotEmpty)
                      model.reasoningNote!,
                  ].join(' · '),
                  style: prism.AppTextStyle.caption2
                      .of(context)
                      .copyWith(color: scheme.onSurfaceVariant),
                ),
            ],
          ),
          trailing: prism.IconButton(
            key: Key('llm-delete-model-${model.id}'),
            tooltip: l10n.delete,
            onPressed: onDelete,
            icon: const Icon(LucideIcons.trash2, size: 15),
            style: prism.ButtonStyle.from(iconSize: 15),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        ),
        if (!isLast) prism.Divider(height: 1, thickness: 1),
      ],
    );
    // 整行按压编辑显示名。
    return prism.PressRegion(
      onTap: onEdit,
      shape: prism.AppShape.all(prism.AppCorner.none),
      overlay: prism.PressRegion.pressOverlay,
      child: row,
    );
  }
}
