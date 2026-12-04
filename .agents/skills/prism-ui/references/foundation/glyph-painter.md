# GlyphPainter

在任意绘制尺寸内绘制 glyph 线稿并按进度转换填充

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/icons/glyph_painter.dart#L17)

导入：`import 'package:prism_ui/icons/icons.dart' as icons;`

公开入口：`GlyphPainter`。

## 参数与用法

构造器需传 `glyph`、`fill` 与 `color`。fill 为 0 时绘制线稿，为 1 时填满主体，中间值平滑加深填充并过渡细节镂空。通常由 [`GlyphIcon`](glyph-icon.md) 使用，也可直接放入 `CustomPaint`。

```dart
CustomPaint(
  painter: icons.GlyphPainter(glyph: glyph, fill: 0.5, color: color),
)
```
