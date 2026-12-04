# LiquidGlassVeil

在子内容后放置可动画的玻璃感遮罩层

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/liquid_glass_capture.dart#L194)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

声明位于 Dart `part` 文件 `liquid_glass_capture.dart`。使用上面的导入路径，不要直接导入该文件。

公开入口：`LiquidGlassVeil`。

## 参数与用法

接收 `Animation<Color?> color` 与可选 child。遮罩本身参与采样回放，使其上方 pane 读取正确的调暗结果。颜色为空或透明时不创建 veil layer。
