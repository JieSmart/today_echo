# DecorationListItem

将 ListRow、Card、圆角、分隔线和排序尾部组合成标准装饰列表行。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/list_selected.dart#L15)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

声明位于 Dart `part` 文件 `list_selected.dart`。使用上面的导入路径，不要直接导入该文件。

公开入口：`DecorationListItem`。

## 交互与状态

`title` 必传，`subtitle`、`leading`、`trailing`、`isSelected`、`onPressed` 和 `contentPadding` 可选。组件从 [`ItemPositionProvider`](../foundation/item-position-provider.md) 读取首尾位置，从 [`SortableItem`](sortable-item.md) 读取排序态。`invalid` 使用错误表面并去除该行两侧分隔线，代理装饰器期间停用普通按压并随抬升进度调整裁剪圆角。

`statesController` 在内部维护并交给 [`Card`](card.md) 与分隔线，使按压、焦点和悬停能联动邻行分隔线。排序态会忽略 leading 的指针并将 trailing 交给 [`SortableTrailing`](sortable-trailing.md)。该文件是 `list.dart` 的 part 文件，直接导入 `list_selected.dart` 不需要也不应作为公开入口，使用包入口或 `list.dart`。

```dart
prism.DecorationListItem(
  title: const Text('同步设置'),
  subtitle: const Text('每天自动执行'),
  isSelected: selected,
  onPressed: openSettings,
)
```
