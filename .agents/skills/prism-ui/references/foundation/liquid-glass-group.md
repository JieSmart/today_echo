# LiquidGlassGroup

令一组玻璃 pane 共享同一光学层级

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/liquid_glass.dart#L86)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`LiquidGlassGroup`。

## 参数与用法

默认按最近 group 边界形成组。提供 `shared` 对象时，身份相同的 group 即使不在同一局部子树也共享层级。用于让同一浮层内多个玻璃控件彼此采样一致。
