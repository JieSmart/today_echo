/// 样张 §1 列表行区（对应迁移最高频形态，showcase-spec §1）。
///
/// 1.1 标准装饰行 ×4（首/中/中/尾）：`DecorationListItem` 自带卡片、圆角、
/// 分隔线与按压联动（首尾圆角、按压高亮、相邻分隔线消失）；
/// 1.2 纯布局行（左右分置，旧 SplitRow 对照）：`ListRow` title/trailing 插槽；
/// 1.3 可选中行；1.4 顶部对齐的多行侧内容；1.5 空状态（嵌在区块内）。
library;

import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart' as icons;
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../../l10n/app_localizations.dart';
import '../showcase_state.dart';

/// §1 列表行区。
Widget listSection(BuildContext context, ShowcaseState state, VoidCallback refresh) {
  final l10n = AppLocalizations.of(context)!;
  final body = prism.AppTextStyle.body.of(context, emphasized: true);

  return prism.generateSection(
    title: '1 · 列表行区',
    items: [
      // 1.1 标准装饰行 ×4（首行带 leading glyph，尾行 trailing 放 MetaChip）。
      prism.DecorationListItem(
        title: Text('周会讨论', style: body),
        subtitle: Text('11 月 23 日 · 3 分钟 · 已转写'),
        leading: const icons.GlyphIcon(icons.Glyphs.pin),
        onPressed: () {},
      ),
      prism.DecorationListItem(
        title: Text('散步时的想法', style: body),
        subtitle: Text('11 月 22 日 · 12 条'),
        onPressed: () {},
      ),
      prism.DecorationListItem(
        title: Text('睡前复盘', style: body),
        subtitle: Text('11 月 21 日 · 8 条'),
        onPressed: () {},
      ),
      prism.DecorationListItem(
        title: Text('深夜灵感', style: body),
        subtitle: Text('11 月 20 日 · 5 条'),
        trailing: prism.MetaChip(label: '已总结'),
        onPressed: () {},
      ),
      // 1.2 纯布局行：设置行形态（左标题右控件），不折行。
      prism.ListRow(
        title: Text('自动开始录音'),
        trailing: prism.Switch(
          value: state.ambient,
          semanticLabel: '自动开始录音',
          onChanged: (v) {
            state.ambient = v;
            refresh();
          },
        ),
      ),
      prism.ListRow(
        title: Text('降噪强度'),
        trailing: Text('标准', style: prism.AppTextStyle.footnote.of(context)),
      ),
      // 1.3 可选中行：选中态样式区分明显，语义树可读。
      prism.DecorationListItem(
        title: Text('选中行（归置里的当前段）', style: body),
        isSelected: true,
        onPressed: () {},
      ),
      prism.DecorationListItem(
        title: Text('未选中行', style: body),
        isSelected: false,
        onPressed: () {},
      ),
      // 1.4 顶部对齐的多行侧内容。
      prism.ListRow(
        alignment: prism.ListRowAlignment.top,
        title: Text('夜间模式备注'),
        subtitle: Text('晚上九点半之后自动降低界面亮度，不影响录音与转写。'),
        trailing: Text('已开启', style: prism.AppTextStyle.footnote.of(context)),
      ),
      // 1.5 空状态：插画/标题/说明/按钮错落入场（嵌在区块内限高展示）。
      SizedBox(
        height: 240,
        child: prism.NullStatus(
          illustration: prism.Illustration.search,
          label: l10n.emptyDay,
          description: '打开录音会自动开始；这一天还没有声音，就没有片段。',
          action: prism.TextButton(onPressed: () {}, child: const Text('去录音')),
        ),
      ),
    ],
    footer:
        '按压任一行：本行高亮 + 相邻分隔线消失；首尾行圆角正确；'
        '左右分置不折行；选中态语义可读；textScaler 2.0 下 subtitle 折行不溢出',
  );
}
