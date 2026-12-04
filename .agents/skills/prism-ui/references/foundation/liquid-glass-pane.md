# LiquidGlassPane

将自定义绘制的几何注册为可被 Host 捕获的玻璃层

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/liquid_glass.dart#L1168)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`LiquidGlassPane`。

## 用法与资源

构造器接收 shader 就绪回调 `onReady`。每帧调用 `paint(context, rect, shape:, style:)`，可附加阴影、glow、捕获 hold、holdFrost、steadyFrost、rim 和 group。outline 与 goo 不支持 shadows，rim 仅适用于 corners。render object 销毁时调用 `dispose`，不再绘制时可调用 `clear`。

```dart
pane.paint(
  context,
  bounds,
  shape: const prism.LiquidGlassCorners(prism.AppRadius.md),
  style: style,
)
```
