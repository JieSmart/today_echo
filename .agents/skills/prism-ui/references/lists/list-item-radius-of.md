# listItemRadiusOf

将列表条目的位置转换成首尾圆角配置。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/list_selected.dart#L6)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

声明位于 Dart `part` 文件 `list_selected.dart`。使用上面的导入路径，不要直接导入该文件。

公开入口：`listItemRadiusOf`。

## 位置

传入可空的 [`ItemPosition`](../foundation/item-position.md)。`start` 和 `startAndEnd` 得到顶部 `AppCorner.xl`，`end` 和 `startAndEnd` 得到底部 `AppCorner.xl`，中间位置两端均为零圆角。没有位置时按中间行处理。该函数由 [`DecorationListItem`](decoration-list-item.md) 使用。

```dart
final radius = prism.listItemRadiusOf(position);
```
