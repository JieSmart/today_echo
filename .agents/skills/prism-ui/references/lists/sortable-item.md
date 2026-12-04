# SortableItem

为列表行提供排序上下文和可拖拽入口。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/sortable.dart#L77)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`SortableItem`、`SortableItem.maybeOf`、`SortableItem.isSorting`。

## 组合

`index` 与 `child` 必传。组件读取最近的 [`SortModeScope`](sort-mode-scope.md)，将 `(index, sorting)` 放入内部作用域，并在排序状态启用 [`ReorderDragStartListener`](reorder-drag-start-listener.md)。静态 `maybeOf` 返回后代可用的 [`SortableItemData`](sortable-item-data.md)，`isSorting` 直接返回布尔状态。

```dart
prism.SortableItem(
  index: index,
  child: prism.DecorationListItem(title: Text(name), trailing: trailing),
)
```
