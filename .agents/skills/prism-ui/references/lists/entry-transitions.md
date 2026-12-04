# EntryTransitions

按键管理条目的进入、退出和分组位置。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/animated_entries.dart#L13)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`EntryTransitions`。

## 生命周期

构造时传入 `vsync` 与 `onLeft`。宿主可用 `TickerProviderStateMixin` 支持多个键同时过渡。`sync(entries, next, keyOf, duration)` 为增删安排动画并返回包含退出项的列表。也可用 `enter`、`leave` 单独驱动某个键，使用 `animationOf`、`isLeaving` 或 `leaving` 读取状态。退出到零后，`onLeft` 在微任务中通知宿主移除条目。

`place(keys, trailing: ...)` 更新留下的条目的分组位置，退出项沿用已记录的位置，未记录时 `positionOf` 返回 `ItemPosition.middle`。宿主销毁时调用 `dispose()`。整组使用方式见 [`AnimatedEntries`](animated-entries.md)，单项渲染见 [`EntryTransition`](entry-transition.md)。
