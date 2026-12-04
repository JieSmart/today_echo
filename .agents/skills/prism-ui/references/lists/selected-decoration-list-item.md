# SelectedDecorationListItem

在标准装饰行尾部提供圆形选择框并分派编辑或普通点击。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/list_selected.dart#L113)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

声明位于 Dart `part` 文件 `list_selected.dart`。使用上面的导入路径，不要直接导入该文件。

公开入口：`SelectedDecorationListItem`。

## 选择逻辑

`isSelected`、`onSelected`、`title` 和 `onPressed` 必传，其余字段与 [`DecorationListItem`](decoration-list-item.md) 对应。点击行时，`isEditing: true` 调用 `onSelected`，否则调用 `onPressed`。尾部复选框始终调用 `onSelected`，`invalid` 与最小垂直内边距继续传递给行。

```dart
prism.SelectedDecorationListItem(
  isSelected: selected,
  isEditing: editing,
  title: Text(name),
  onSelected: toggle,
  onPressed: open,
)
```
