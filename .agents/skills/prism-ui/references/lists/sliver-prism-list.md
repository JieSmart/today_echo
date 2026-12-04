# SliverPrismList

以估算行高支持远距离跳转的惰性列表 sliver。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/prism_list.dart#L12)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`SliverPrismList`。

## 构建策略

`itemCount` 和 `itemBuilder` 必传。`itemExtent` 已知且 `gap` 为零时使用固定高度列表。其他情况使用 [`SuperSliverList`](super-sliver-list.md)，远跳时按 `estimatedItemExtent` 估算未布局行，默认估值为 `64.0`。`gap` 会在行之间插入方形间距并保留语义索引。

`findChildIndexCallback` 用于键控子项在重排后恢复状态。`listController` 支持按索引跳转，但使用它时 `gap` 必须为 `0`，且 `itemExtent` 必须为 `null`。`addRepaintBoundaries` 默认开启，`anchorAtEnd` 让停在末尾的列表在行高逐步确定时保持末尾可见。

```dart
CustomScrollView(slivers: [
  prism.SliverPrismList(
    itemCount: rows.length,
    estimatedItemExtent: 72,
    itemBuilder: (_, index) => rows[index],
  ),
])
```
