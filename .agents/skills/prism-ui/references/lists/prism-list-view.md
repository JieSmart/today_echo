# PrismListView

将 `SliverPrismList` 包装成可直接使用的滚动视图。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/prism_list.dart#L95)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`PrismListView`。

## 滚动参数

列表参数与 [`SliverPrismList`](sliver-prism-list.md) 对应，滚动参数继承自 `BoxScrollView`，包括 `controller`、`scrollDirection`、`reverse`、`physics`、`shrinkWrap`、`padding`、`scrollCacheExtent`、`keyboardDismissBehavior` 和 `clipBehavior`。`semanticChildCount` 自动设为 `itemCount`。

```dart
prism.PrismListView(
  controller: controller,
  itemCount: records.length,
  gap: 8,
  itemBuilder: (_, index) => recordRow(records[index]),
)
```
