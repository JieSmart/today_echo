# UnfoldEntryTransition

按分组内的可见位置错开各行滑入和淡入的时机。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/collapsible_section.dart#L469)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`UnfoldEntryTransition`、`UnfoldEntryTransition.curveOf`。

## 动画输入

每行传入共享的 `animation`、从零开始的 `index`、大于零的预计可见项数 `visibleCount` 以及 `child`。越靠近可见范围中央，淡入越早。外层可另用 `SizeTransition` 管理整组占位。`duration` 为 240 毫秒，`curveOf(controller)` 提供展开减速和收起加速的曲线。见 [`SliverCollapsibleGroups`](sliver-collapsible-groups.md)。
