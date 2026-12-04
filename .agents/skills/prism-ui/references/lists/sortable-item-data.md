# SortableItemData

描述排序行下标和当前排序状态的记录类型。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/sortable.dart#L72)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 字段

这是一个记录类型，包含 `int index` 和 `bool sorting`。`SortableItem.maybeOf(context)` 返回该类型或 `null`，[`SortableTrailing`](sortable-trailing.md) 以此决定普通尾部和排序把手的过渡。该值由 [`SortableItem`](sortable-item.md) 根据最近的 [`SortModeScope`](sort-mode-scope.md) 创建。
