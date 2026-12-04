# LiquidGlassFade

按图层透明度淡出子树并保留其中玻璃的背景采样语义

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/liquid_glass_capture.dart#L81)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

声明位于 Dart `part` 文件 `liquid_glass_capture.dart`。使用上面的导入路径，不要直接导入该文件。

公开入口：`LiquidGlassFade`、`LiquidGlassFade.push`。

## 参数与用法

接收 `Animation<double> opacity` 和可选 child。其内部 pane 在淡出时仍可正确读取后方内容。自定义 render object 做 opacity push 时可使用静态 `push(context, offset, alpha, painter)`。
