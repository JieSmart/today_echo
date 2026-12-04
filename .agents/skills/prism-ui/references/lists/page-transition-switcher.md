# PageTransitionSwitcher

用两条动画连接子组件的进入、离开和反向返回。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/fade_through.dart#L41)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`PageTransitionSwitcher`、`PageTransitionSwitcher.defaultLayoutBuilder`。

## 切换规则

`transitionBuilder` 必传，`child` 可为 `null`，`duration` 默认 300 毫秒。初始子组件直接显示。后续根据类型与键决定保留既有过渡条目或新增条目。正向时新内容放在上方并驱动主动画，旧内容推进次动画。`reverse: true` 时新内容置于刚离开的内容下方，旧内容反转主动画。通过 `layoutBuilder` 自定义排列。

```dart
prism.PageTransitionSwitcher(
  reverse: goingBack,
  transitionBuilder: (child, primary, secondary) => prism.FadeThroughTransition(
    animation: primary, secondaryAnimation: secondary, child: child,
  ),
  child: Text(pageLabel, key: ValueKey(pageId)),
)
```
