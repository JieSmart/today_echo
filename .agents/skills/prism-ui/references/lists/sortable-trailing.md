# SortableTrailing

在普通尾部内容和排序把手之间播放宽度、位置和缩放过渡。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/sortable.dart#L300)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`SortableTrailing`。

## 状态输入

`item` 必传，通常直接使用 `SortableItem.maybeOf(context)` 得到的 [`SortableItemData`](sortable-item-data.md)，`child` 是普通模式的尾部内容。排序开启时普通尾部退出、把手从尾侧进入，宽度改变会参与布局，其他运动通过绘制变换完成。普通尾部会在排序态排除焦点和语义。

```dart
final item = prism.SortableItem.maybeOf(context);
prism.SortableTrailing(item: item!, child: const prism.DisclosureIndicator())
```
