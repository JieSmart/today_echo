# SuperSliverList

使用行高估算和索引管理提升远跳性能的基础 sliver。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/sliver_list/super_sliver_list.dart#L75)

导入：`import 'package:prism_ui/sliver_list/super_sliver_list.dart' as sliver;`

公开入口：`SuperSliverList`。

## 必要参数

继承 `SliverMultiBoxAdaptorWidget` 的 `delegate` 必传，`extentEstimation` 必须返回非零估值。可选 `listController` 支持按索引跳转，`anchorAtEnd` 在当前视口位于列表末尾时锁住末尾。列表会在测得真实行高后修正估算，键控子项可在移动后恢复到正确位置。

```dart
sliver.SuperSliverList(
  delegate: SliverChildBuilderDelegate(buildRow, childCount: count),
  extentEstimation: (_, _) => 64,
)
```
