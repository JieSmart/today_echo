# DetailButton

在固定的最小交互区域中布置带提示的尾部图标按钮。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/sortable.dart#L130)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`
图标另需：`import 'package:prism_ui/icons/icons.dart' as icons;`

公开入口：`DetailButton`。

## 参数

`glyph`、`tooltip` 和 `onPressed` 必传。按钮外包一个 [`kMinInteractiveDimension`](../foundation/k-min-interactive-dimension.md) 方形，`onPressed: null` 时交给 Flutter 表示禁用。用于与 [`DisclosureIndicator`](disclosure-indicator.md) 或 [`SortHandle`](sort-handle.md) 对齐尾部列。

```dart
prism.DetailButton(
  glyph: icons.Glyphs.more,
  tooltip: '查看详情',
  onPressed: showDetails,
)
```
