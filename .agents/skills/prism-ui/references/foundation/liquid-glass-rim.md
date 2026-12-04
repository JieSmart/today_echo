# LiquidGlassRim

配置玻璃超椭圆边缘不同方位的暗线和亮度

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/liquid_glass.dart#L536)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`LiquidGlassRim`、`LiquidGlassRim.alert`、`LiquidGlassRim.menu`。

## 参数与预设

构造器需要 `side`、`corner`、`flat`、`shine` 四个强度。`alert(colorScheme)` 与 `menu(colorScheme)` 按明暗模式提供预设，`scale(t)` 将强度按比例缩放，`paintLine(canvas, rect, radius)` 在 pane 外侧绘制边线。

pane 的 rim 需搭配圆角形状使用，外框描线可直接用 `paintLine`。
