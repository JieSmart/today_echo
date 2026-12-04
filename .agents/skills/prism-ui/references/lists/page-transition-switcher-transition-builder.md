# PageTransitionSwitcherTransitionBuilder

定义一个子组件如何绑定主要和次要过渡动画。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/fade_through.dart#L34)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 回调输入

按顺序接收 `child`、`primaryAnimation`、`secondaryAnimation` 并返回过渡组件。两条动画描述进入和被替换的过程，反向切换时会改用相反的驱动方式。见 [`PageTransitionSwitcher`](page-transition-switcher.md) 中组合 [`FadeThroughTransition`](fade-through-transition.md) 的示例。
