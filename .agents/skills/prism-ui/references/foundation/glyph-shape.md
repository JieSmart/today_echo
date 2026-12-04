# GlyphShape

定义图标可绘制的矢量形状基类

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/icons/glyph.dart#L18)

导入：`import 'package:prism_ui/icons/icons.dart' as icons;`

公开入口：`GlyphShape`。

## 类型族

sealed 抽象类型包含 [`GlyphBox`](glyph-box.md)、[`GlyphCircle`](glyph-circle.md)、[`GlyphOval`](glyph-oval.md)、[`GlyphArc`](glyph-arc.md)、[`GlyphLink`](glyph-link.md)、[`GlyphPath`](glyph-path.md) 和 [`GlyphPolyline`](glyph-polyline.md)。构造形状时可指定 [`GlyphRole`](glyph-role.md)，solid 会令路径填充而非描边。所有坐标均在 Glyph 的 24 单位网格中。
