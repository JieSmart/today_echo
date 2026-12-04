# Glyph

将一组矢量路径组合成可填充动画的图标

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/icons/glyph.dart#L8)

导入：`import 'package:prism_ui/icons/icons.dart' as icons;`

公开入口：`Glyph`。

## 参数与约束

构造器接收 `List<GlyphShape>`，`matchTextDirection` 默认 false。坐标使用 24×24 设计网格，标准描边宽度为 1.8。图形由 body、detail、line 角色组合。

```dart
const glyph = icons.Glyph([
  icons.GlyphCircle(12, 12, 8),
  icons.GlyphCircle(12, 12, 3, role: icons.GlyphRole.detail),
]);
```
