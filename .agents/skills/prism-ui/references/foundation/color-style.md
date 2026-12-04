# ColorStyle

选择由种子色生成配色时采用的色调风格

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/color.dart#L12)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

枚举值：`vivid`、`tinted`、`soft`、`monochrome`。

## 选项

`vivid` 与 `tinted` 使用 content 动态方案并保留较鲜明的主色，`soft` 使用 tonal spot，`monochrome` 使用单色方案。主题的默认种子方案采用 `soft`，直接调用 [`seededColorScheme`](seeded-color-scheme.md) 默认采用 `vivid`。

```dart
final scheme = prism.ColorScheme.fromSeed(
  seedColor: const Color(0xff6750a4),
  brightness: Brightness.dark,
  style: prism.ColorStyle.tinted,
);
```
