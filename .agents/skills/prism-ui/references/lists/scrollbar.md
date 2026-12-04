# Scrollbar

提供带悬停强调和精细拖动提示的 Prism 滚动条。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/scroll.dart#L29)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`Scrollbar`、`Scrollbar.ambient`。

## 两种构造

默认构造必传 `child` 和 `controller`，可用 `thumbVisibility` 固定显示，`padding` 调整轨道，`onScrub` 接收拖动速率并在松手时收到 `null`。默认构造会抑制同一控制器由外层滚动行为添加的重复滚动条。`.ambient` 适用于滚动行为已经负责避免重复的场景，不提供 `onScrub`。

触摸平台上，拖拇指时横向偏离抓取点会把纵向滚动速率降到 `1`、`0.5`、`0.25` 或 `0.125`，桌面维持完整速率。滚动位置若混入 [`ScrubbableScrollPosition`](scrubbable-scroll-position.md)，组件会标记其 `isScrubbing`。

```dart
prism.Scrollbar(
  controller: controller,
  child: ListView(controller: controller, children: children),
)
```
