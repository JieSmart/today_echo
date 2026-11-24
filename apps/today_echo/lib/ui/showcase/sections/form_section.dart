/// 样张 §3 表单与控件区（showcase-spec §3）。
///
/// 3.1 文本输入 ×2（单行 / 多行带计数）+ 禁用；3.2 搜索框（清除 + 无结果
/// 文案演示）；3.3 密钥输入；3.4 开关 ×2 + 禁用；3.5 滑条（20 档吸附）；
/// 3.6 分段控制；3.7 三态复选；3.8 自组下拉（PopupAnchor + PopupMenu，
/// 复刻飞书接收目标场景）；3.9 按钮全家福；3.10 提示气泡。
library;

import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart' as icons;
import 'package:prism_ui/prism_ui.dart' as prism;

import '../showcase_state.dart';

/// §3 表单与控件区。
Widget formSection(BuildContext context, ShowcaseState state, VoidCallback refresh) {
  return prism.generateSection(
    title: '3 · 表单与控件区',
    items: [
      // 3.1 文本输入 ×2 + 禁用态一行。
      prism.TextField(
        key: const Key('showcase-text-single'),
        decoration: const prism.InputDecoration(hintText: '写下此刻的想法'),
      ),
      prism.TextField(
        key: const Key('showcase-text-multi'),
        controller: state.note,
        maxLines: 4,
        maxLength: 280,
        decoration: const prism.InputDecoration(hintText: '记录一次完整的回顾……'),
      ),
      prism.TextField(
        key: const Key('showcase-text-disabled'),
        enabled: false,
        decoration: const prism.InputDecoration(hintText: '禁用态输入框'),
      ),
      // 3.2 搜索框：清除按钮点击清空并回调；键盘动作 search；
      // 无结果文案来自 UiLocalizations.noSearchResults（中文映射）。
      _SearchDemo(state: state, refresh: refresh),
      // 3.3 密钥输入：显示/隐藏切换（UiLocalizations.showPassword/hidePassword）。
      prism.SecretTextFormField(
        key: const Key('showcase-secret-field'),
        controller: state.secret,
        decoration: const prism.InputDecoration(hintText: '大模型 API 密钥'),
      ),
      // 3.4 开关 ×2 + 禁用（semanticLabel 必填）。
      prism.ListRow(
        title: const Text('自动开始录音'),
        trailing: prism.Switch(
          key: const Key('showcase-switch-ambient'),
          value: state.ambient,
          semanticLabel: '自动开始录音',
          onChanged: (v) {
            state.ambient = v;
            refresh();
          },
        ),
      ),
      prism.ListRow(
        title: const Text('监听提示音'),
        trailing: prism.Switch(
          key: const Key('showcase-switch-beep'),
          value: state.beep,
          semanticLabel: '监听提示音',
          onChanged: (v) {
            state.beep = v;
            refresh();
          },
        ),
      ),
      prism.ListRow(
        title: const Text('开机自启（禁用）'),
        trailing: prism.Switch(
          key: const Key('showcase-switch-disabled'),
          value: false,
          semanticLabel: '开机自启（禁用）',
          onChanged: null,
        ),
      ),
      // 3.5 滑条：拖动吸附 20 档；激活时标签气泡显示。
      prism.ListRow(
        title: const Text('静音停止时长'),
        trailing: SizedBox(
          width: 200,
          child: prism.Slider(
            key: const Key('showcase-slider'),
            value: state.silenceSeconds,
            min: 0,
            max: 100,
            divisions: 20,
            label: '${state.silenceSeconds.round()} 秒',
            onChanged: (v) {
              state.silenceSeconds = v;
              refresh();
            },
          ),
        ),
      ),
      // 3.6 分段控制：高度固定 44；textScaler 2.0 下标签省略不溢出。
      prism.ListRow(
        title: const Text('总结周期'),
        trailing: SizedBox(
          width: 220,
          child: prism.SegmentedControl<String>(
            key: const Key('showcase-segmented'),
            segments: const [('day', '日'), ('week', '周'), ('month', '月')],
            value: state.summaryRange,
            onChanged: (v) {
              state.summaryRange = v;
              refresh();
            },
          ),
        ),
      ),
      // 3.7 复选框三态（true/false/null 可点击流转）。
      prism.ListRow(
        title: const Text('包含最近删除'),
        trailing: prism.Checkbox(
          key: const Key('showcase-checkbox'),
          value: state.includeTrash,
          onChanged: (v) {
            state.includeTrash = v;
            refresh();
          },
        ),
      ),
      // 3.8 自组下拉（M6 关键形态）：PopupAnchor 锚定一行 ListRow，
      // trailing 当前值（普通 Text + Flexible，**不用 PopupValueText**：其
      // AnimatedSize 在窗口尺寸变化 / 减少动效零时长下触发库内
      // RenderAnimatedSize 断言，与设置页飞书接收目标同构，见
      // settings_sections.dart）+ caretDown；菜单 4 选项 + 分组。
      _ReceiveTargetDropdown(state: state, refresh: refresh),
      // 3.9 按钮全家福 + 禁用态各一。
      Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          prism.FilledButton(onPressed: () {}, child: const Text('保存')),
          prism.TonalButton(glyph: icons.Glyphs.check, label: '恢复', onPressed: () {}),
          prism.OutlinedButton(onPressed: () {}, child: const Text('重置')),
          prism.TextButton.icon(
            onPressed: () {},
            icon: const icons.GlyphIcon(icons.Glyphs.close),
            label: const Text('取消'),
          ),
          prism.IconButton(
            tooltip: '更多',
            onPressed: () {},
            icon: const icons.GlyphIcon(icons.Glyphs.more),
          ),
          prism.TonalButtonGroup(
            size: prism.TonalButtonSize.section,
            children: [
              prism.IconButton(
                tooltip: '上一个',
                onPressed: () {},
                icon: const icons.GlyphIcon(icons.Glyphs.chevronBack),
              ),
              prism.IconButton(
                tooltip: '下一个',
                onPressed: () {},
                icon: const icons.GlyphIcon(icons.Glyphs.chevronForward),
              ),
            ],
          ),
          // 禁用态：对比度下降但不消失。
          prism.FilledButton(onPressed: null, child: const Text('保存')),
          prism.TonalButton(label: '恢复', onPressed: null),
          prism.OutlinedButton(onPressed: null, child: const Text('重置')),
          prism.TextButton(onPressed: null, child: const Text('取消')),
          prism.IconButton(onPressed: null, icon: const icons.GlyphIcon(icons.Glyphs.more)),
        ],
      ),
      // 3.10 提示气泡：桌面悬停（HoverTooltip）+ 长按（Tooltip）+
      // 截断长按（TooltipText）。
      prism.ListRow(
        title: const Text('悬停提示'),
        trailing: prism.HoverTooltip(
          message: '悬停看到的完整提示内容',
          child: prism.IconButton(
            tooltip: '悬停提示',
            onPressed: () {},
            icon: const icons.GlyphIcon(icons.Glyphs.pin),
          ),
        ),
      ),
      prism.ListRow(
        title: const Text('长按提示'),
        trailing: prism.Tooltip(
          message: '长按看到的完整提示内容',
          child: prism.IconButton(
            tooltip: '长按提示',
            onPressed: () {},
            icon: const icons.GlyphIcon(icons.Glyphs.pin),
          ),
        ),
      ),
      prism.ListRow(
        title: const prism.TooltipText(
          text: Text('这是一段会被截断的长标题文字，长按可看到完整内容', maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ),
    ],
    footer:
        '提示文案中文；聚焦边框 Prism 样式；开关 52×32 可点击可拖动、'
        'semanticLabel 进语义树；滑条吸附 20 档；分段 44 高标签省略；'
        '下拉勾选态 + Escape 逐级关闭；按钮主次层级一眼可辨；'
        '禁用态对比度下降但不消失',
  );
}

/// 3.2 搜索框演示：过滤两行样本，无匹配时显示 noSearchResults 映射文案。
final class _SearchDemo extends StatefulWidget {
  const _SearchDemo({required this.state, required this.refresh});

  final ShowcaseState state;
  final VoidCallback refresh;

  @override
  State<_SearchDemo> createState() => _SearchDemoState();
}

final class _SearchDemoState extends State<_SearchDemo> {
  /// 样本记录（真实产品语境，showcase-spec §10）。
  static const _samples = ['周会讨论', '散步时的想法'];

  @override
  Widget build(BuildContext context) {
    final query = widget.state.search.text.trim();
    final matches = _samples.where((s) => s.contains(query)).toList();
    final showEmpty = query.isNotEmpty && matches.isEmpty;
    final noResults = prism.UiLocalizations.of(context).noSearchResults;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        prism.SearchField(
          key: const Key('showcase-search-field'),
          controller: widget.state.search,
          hintText: '搜索记录',
          onChanged: (_) => widget.refresh(),
        ),
        if (showEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 16),
            child: Text(
              noResults,
              style: prism.AppTextStyle.footnote
                  .of(context)
                  .copyWith(color: prism.ColorScheme.of(context).onSurfaceVariant),
            ),
          ),
        for (final sample in matches)
          prism.ListRow(
            leading: const icons.GlyphIcon(icons.Glyphs.search),
            title: Text(sample),
            trailing: prism.MetaChip(label: '3 分钟'),
          ),
      ],
    );
  }
}

/// 3.8 自组下拉：锚定行 + PopupMenu（勾选态；值文本与设置页同构用
/// 普通 Text + Flexible——BACKLOG P3 潜伏崩溃点：PopupValueText 的
/// AnimatedSize 在窗口尺寸变化 / 减少动效零时长下触发库内
/// RenderAnimatedSize 断言，样张不再收录该形态）。
final class _ReceiveTargetDropdown extends StatelessWidget {
  const _ReceiveTargetDropdown({required this.state, required this.refresh});

  final ShowcaseState state;
  final VoidCallback refresh;

  /// 复刻 settings_sections.dart 的 4 个选项（PRODUCT 口径）。
  static const _options = ['open_id', 'user_id', 'chat_id', 'email'];

  @override
  Widget build(BuildContext context) {
    final scheme = prism.ColorScheme.of(context);
    return prism.PopupAnchor(
      targetBuilder: (open) => prism.Card(
        key: const Key('showcase-receive-target'),
        // 整行作为按压目标（PopupAnchor 要求子树内 PressSurface 启用）。
        onPressed: open,
        child: prism.ListRow(
          title: const Text('接收目标'),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  state.receiveTarget,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: prism.AppTextStyle.footnote.of(context).copyWith(color: scheme.onSurface),
                ),
              ),
              const SizedBox(width: 4),
              icons.GlyphIcon(icons.Glyphs.caretDown, size: 16, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
      popupBuilder: (_) => prism.PopupMenu(
        items: [
          for (final (i, option) in _options.indexed)
            prism.PopupMenuItem(
              label: option,
              section: i == 0 ? const prism.PopupMenuSection(title: '接收目标类型') : null,
              checked: state.receiveTarget == option,
              onPressed: () {
                state.receiveTarget = option;
                refresh();
              },
            ),
        ],
      ),
    );
  }
}
