# ListRow

提供前置、标题、副标题和尾部插槽的纯布局列表行。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/list_row.dart#L16)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`
图标另需：`import 'package:prism_ui/icons/icons.dart' as icons;`

公开入口：`ListRow`。

## 布局参数

`title` 必传，`leading`、`subtitle`、`trailing` 可省略。组件只负责布局，不提供卡片背景、按压、焦点或语义按钮行为，外层可使用 [`Card`](card.md) 或 [`DecorationListItem`](decoration-list-item.md)。`padding` 默认水平 16，`horizontalTitleGap` 默认 16，`minVerticalPadding` 默认 [`listRowVerticalPadding`](../foundation/list-row-vertical-padding.md)，`minHeight` 默认 [`listRowMinHeight`](../foundation/list-row-min-height.md)。

尾部宽度较大时，标题和尾部共享可用宽度，尾部至少保留约半行的空间。`alignment: ListRowAlignment.top` 适合多行侧内容。安全区的水平边距会被合并到行内边距。

```dart
prism.ListRow(
  leading: const icons.GlyphIcon(icons.Glyphs.pin),
  title: const Text('联系人'),
  subtitle: const Text('最近同步于今天'),
  trailing: const Text('已完成'),
)
```
