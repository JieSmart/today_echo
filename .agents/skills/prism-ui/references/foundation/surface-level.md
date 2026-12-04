# SurfaceLevel

表示页面、卡片、区块或内嵌控件所在的表面层级

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/surface.dart#L10)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

枚举值：`page`、`card`、`block`、`inset`。

## 用法

成员为 `page`、`card`、`block`、`inset`。`next` 获取更高层级，`floatingOf(colorScheme)` 按亮度选择浮层级别，`colorOf(colorScheme)` 将层级映射到方案表面色。深色层级逐步抬亮。
