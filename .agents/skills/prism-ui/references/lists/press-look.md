# PressLook

选择表面按住时的视觉效果。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/card_surface.dart#L10)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

枚举值：`ink`、`tint`、`none`。

## 枚举值

`ink` 随按压进度把 `inkColor` 叠在背景上。`tint` 在浅色主题降低表面的透明度，在深色主题将表面向白色混合。`none` 禁用这两种按压着色。火花由 `CardSurface.sparkles` 单独提供，见 [`CardSurface`](card-surface.md)。
