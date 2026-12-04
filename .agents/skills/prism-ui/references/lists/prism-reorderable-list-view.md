# PrismReorderableListView

提供带可选头尾内容的可拖拽重排滚动视图。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/prism_list.dart#L180)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`PrismReorderableListView`。

## 组成

必传 `itemCount`、`itemBuilder`、`onReorderItem` 和 `proxyDecorator`。`header` 与 `footer` 作为包围 sliver，`padding` 包住整组内容。`controller`、`scrollCacheExtent`、`itemExtent` 和 `estimatedItemExtent` 控制滚动与估算。行仍需自行放置拖拽起点。

```dart
prism.PrismReorderableListView(
  itemCount: rows.length,
  onReorderItem: moveRow,
  proxyDecorator: prism.commonProxyDecorator,
  itemBuilder: (_, index) => prism.ReorderDragStartListener(
    index: index,
    child: rows[index],
  ),
)
```
