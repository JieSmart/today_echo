# ThemeCrossFade

切换主题后将上一帧作为淡出快照覆盖显示

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/theme_cross_fade.dart#L10)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`ThemeCrossFade`。

## 参数与用法

包裹需要主题切换的子树，`duration` 默认使用 [`kThemeAnimationDuration`](k-theme-animation-duration.md)。新主题立即参与布局与构建，旧画面从快照淡出，因此不会逐帧插值主题并使所有依赖者重建。尺寸变化、应用进入后台或禁用动画时可能不采集快照，过渡会直接显示新内容。

```dart
prism.ThemeCrossFade(child: app)
```
