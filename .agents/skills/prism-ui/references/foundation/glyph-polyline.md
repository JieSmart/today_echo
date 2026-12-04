# GlyphPolyline

由可逐点圆角化的顶点列表生成折线路径

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/icons/glyph.dart#L179)

导入：`import 'package:prism_ui/icons/icons.dart' as icons;`

公开入口：`GlyphPolyline`。

## 参数与约束

传入 `vertices`，可设 `closed` 和 role。顶点半径会限制在相邻线段一半以内。至少应提供足够顶点构成有效路径。
