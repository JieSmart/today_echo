# AnimatedGlyph

在 glyph 线稿与填充态之间动画过渡并在填充时轻弹

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/icons/animated_glyph.dart#L10)

导入：`import 'package:prism_ui/icons/icons.dart' as icons;`

公开入口：`AnimatedGlyph`。

## 参数与用法

必填 `glyph` 与 `filled`。从未填充切到填充会播放约 350 毫秒的填充和缩放弹跳，反向只撤回填充。尺寸与颜色仍由图标主题控制。

```dart
icons.AnimatedGlyph(glyph: icons.Glyphs.pin, filled: isPinned)
```
