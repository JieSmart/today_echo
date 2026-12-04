# ListController

通过索引和对齐值跳转到惰性列表条目。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/sliver_list/super_sliver_list.dart#L31)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 连接与跳转

传给 `SliverPrismList.listController` 或 `SuperSliverList.listController`。组件挂载后控制器才附着，调用 `jumpToItem` 前应确认 `isAttached` 且滚动控制器有客户端。必传 `index`、`scrollController` 和 `alignment`，其中 `alignment` 遵循视口对目标的对齐比例。无法得到有限偏移时不动作，已经位于相应边界时也不重复跳转。宿主销毁时调用 `dispose()`。

```dart
// 列表挂载后，在事件回调中使用已经传给列表的控制器。
if (listController.isAttached && scrollController.hasClients) {
  listController.jumpToItem(
    index: 120,
    scrollController: scrollController,
    alignment: 0.5,
  );
}
```
