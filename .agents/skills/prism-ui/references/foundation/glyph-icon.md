# GlyphIcon

根据图标主题绘制指定 glyph 并支持填充态

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/icons/glyph_icon.dart#L5)

导入：`import 'package:prism_ui/icons/icons.dart' as icons;`

公开入口：`GlyphIcon`。

## 参数与用法

位置参数为 `glyph`，可传 fill、size、color。未指定时使用 `IconThemeData` 的 fill、size、color 和 opacity。标记 `matchTextDirection` 的 glyph 会在 RTL 环境水平镜像。

```dart
icons.GlyphIcon(icons.Glyphs.search, size: 20)
```
