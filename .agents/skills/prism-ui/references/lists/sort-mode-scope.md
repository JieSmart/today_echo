# SortModeScope

向一段子树广播当前是否处于排序模式。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/sortable.dart#L59)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`SortModeScope`、`SortModeScope.maybeOf`。

## 状态

必传 `sorting` 和 `child`。后代通过 `maybeOf(context)` 读取，状态变化会通知依赖者。[`SortableItem`](sortable-item.md) 会据此启用拖拽入口，[`DecorationListItem`](decoration-list-item.md) 会暂停普通点击和菜单并切换尾部控件。

```dart
prism.SortModeScope(sorting: editing, child: section)
```
