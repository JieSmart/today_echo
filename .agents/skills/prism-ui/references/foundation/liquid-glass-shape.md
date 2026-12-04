# LiquidGlassShape

表示自定义 LiquidGlassPane 绘制时使用的玻璃几何

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/liquid_glass.dart#L1101)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`LiquidGlassShape`。

## 类型族

这是 sealed 类型，仅由 [`LiquidGlassCorners`](liquid-glass-corners.md)、[`LiquidGlassOutline`](liquid-glass-outline.md) 和 [`LiquidGlassGoo`](liquid-glass-goo.md) 表示。普通 [`LiquidGlass`](liquid-glass.md) widget 可直接使用 borderRadius 或 clipper，只有自定义 render object 才需构造此族。
