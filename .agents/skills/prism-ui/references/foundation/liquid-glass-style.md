# LiquidGlassStyle

描述玻璃的色调、霜化、折射、边缘高光和光学强度

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/liquid_glass.dart#L104)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`LiquidGlassStyle`、`LiquidGlassStyle.regular`、`LiquidGlassStyle.pill`、`LiquidGlassStyle.banner`、`LiquidGlassStyle.menu`、`LiquidGlassStyle.editMenu`、`LiquidGlassStyle.alert`、`LiquidGlassStyle.tinted`、`LiquidGlassStyle.lens`、`LiquidGlassStyle.lensContent`、`LiquidGlassStyle.lerp`。

## 配置

基础构造器要求 `tint`。`contrast` 调整内容明暗下 tint 厚度，`blur` 与 `haze`、`hazeBlur` 控制霜化，`refraction`、`bevel` 控制折射边缘，`saturation` 与 `brightness` 控制采样画面，`rim`、`rimWidth`、`rimTail`、`rimFocus`、`rimAdded` 控制边缘亮线，另有 `endShade`、`dispersion`、`rimBlur`、`hairline` 与可选 `hairlineSide`。长度单位均为逻辑像素，过小 pane 会压缩 bevel 和 refraction。

## 预设与变换

`regular`、`pill`、`banner`、`menu`、`editMenu`、`alert`、`tinted`、`lens` 与 `lensContent` 提供按亮度适配的预设。`scale(t)` 将显现效果压到 0 到 1，`copyWith` 仅开放 blur 与 hazeBlur，`lerp` 插值两种样式。

```dart
final style = prism.LiquidGlassStyle.regular(context.colorScheme);
```
