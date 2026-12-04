# FadeThroughTransition

将离场淡出和延迟入场淡入组合为一项页面过渡。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/fade_through.dart#L230)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`FadeThroughTransition`。

## 动画段落

必传 `animation` 和 `secondaryAnimation`，可选 `child`。退出内容在时长前 30% 淡出。入场内容在前 30% 保持透明及 `0.92` 倍比例，剩余时段淡入并放大到原尺寸。由动画方向决定应用的过渡，见 [`PageTransitionSwitcher`](page-transition-switcher.md)。
