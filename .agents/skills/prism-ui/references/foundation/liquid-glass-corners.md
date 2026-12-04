# LiquidGlassCorners

以 BorderRadius 描述 pane 的超椭圆圆角形状

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/liquid_glass.dart#L1106)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`LiquidGlassCorners`、`LiquidGlassCorners.circular`。

## 用法

构造器接收 `BorderRadius`，`circular(radius)` 可快速创建统一圆角。实际绘制时每角半径会限制在 pane 短边的一半。
