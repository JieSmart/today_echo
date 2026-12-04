# SelectionBadge

在圆形色块中显示选中或自定义字形。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/selection_mark.dart#L22)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`SelectionBadge`。

## 参数
`size` 默认 22，`glyph` 默认勾号，`tonal` 默认 `false`。普通样式使用主题主色底和 `onPrimary` 图标；色调样式使用低透明度主色底及主色图标。图标尺寸为外径减 6。

```dart
const prism.SelectionBadge(size: 20, tonal: true)
```
