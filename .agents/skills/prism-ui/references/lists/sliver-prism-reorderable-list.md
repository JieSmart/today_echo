# SliverPrismReorderableList

为可拖拽重排列表接入远跳估算的 sliver。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/prism_list.dart#L146)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`SliverPrismReorderableList`。

## 重排

`itemBuilder`、`itemCount` 和 `onReorderItem` 必传，参数其余部分遵循 Flutter `SliverReorderableList`。`estimatedItemExtent` 用于未布局行的远距离定位，`itemExtent` 传给底层列表。行内需要放置 [`ReorderDragStartListener`](reorder-drag-start-listener.md) 或 [`ReorderDragStartListener`](reorder-drag-start-listener.md) 的 Prism 变体，移动后回调 `(from, to)`。

```dart
prism.SliverPrismReorderableList(
  itemCount: rows.length,
  onReorderItem: moveRow,
  itemBuilder: (_, index) => prism.ReorderDragStartListener(
    index: index,
    child: rows[index],
  ),
)
```
