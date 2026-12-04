# LiquidGlassGoo

以路径、胶囊矩形及融合量描述 goo 型玻璃

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/liquid_glass.dart#L1124)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`LiquidGlassGoo`。

## 参数与限制

接收 `path`、`pills` 与 `blends`，可选 `firstRadius`。最多支持 6 个 pills，相邻融合值应对应相邻 pill 对。通常由 GooSurface 自定义集成创建。
