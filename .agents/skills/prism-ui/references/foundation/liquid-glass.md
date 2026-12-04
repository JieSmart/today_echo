# LiquidGlass

在子内容后绘制可模糊、折射并响应按压的玻璃 pane

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/liquid_glass.dart#L721)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`LiquidGlass`、`LiquidGlass.withoutPanes<T>`、`LiquidGlass.buttonBackground`。

## 参数与行为

`style` 必填，`child` 可空。默认形状为胶囊，可用 `borderRadius` 分角，或用 `clipper` 给出自定义路径。自定义路径必须从中心向每条射线只相交一次，才能正确计算折射轮廓。`shadows` 画在玻璃外侧，`pressed` 控制按压发光，显式 `glow` 可覆盖自动 glow。`hold` 与 `steadyFrost` 用于保持捕获纹理稳定。

无 [`LiquidGlassHost`](liquid-glass-host.md) 时 pane 只显示 tint、霜化和边缘，不读取后方实时内容。shader filter 不可用或 shader 加载失败时仍绘制非折射霜化回退。玻璃着色器加载在 UI isolate 发起，失败后进程内不会重复尝试。

```dart
prism.LiquidGlass(
  style: prism.LiquidGlassStyle.pill(context.colorScheme),
  borderRadius: prism.AppRadius.full,
  child: const Toolbar(),
)
```

`withoutPanes(capture)` 在同步执行该闭包期间跳过 pane 绘制，适合录制不应包含玻璃采样对象的图像。`buttonBackground(styleOf)` 返回通用按钮背景 builder，按 widget states 选择玻璃样式。
