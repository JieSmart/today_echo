# TonalButtonTheme

为子树内的 Prism 按钮配置填充、玻璃效果和尺寸。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/button.dart#L404)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`
图标另需：`import 'package:prism_ui/icons/icons.dart' as icons;`

公开入口：`TonalButtonTheme`、`TonalButtonTheme.glassOf`。

## 参数
`grouped` 表示按钮属于共享底色的组，`glass` 为非分组按钮使用各自玻璃面板，`size` 提供默认按钮和图标尺寸，`child` 是要套用主题的子树。`glassOf(context)` 可查询最近主题中按钮是否各自站在玻璃上。

```dart
prism.TonalButtonTheme(
  glass: true,
  size: prism.TonalButtonSize.bar,
  child: prism.IconButton(onPressed: onSearch, icon: const icons.GlyphIcon(icons.Glyphs.search)),
)
```
