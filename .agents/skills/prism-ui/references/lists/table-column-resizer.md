# TableColumnResizer

在表格上覆盖可拖动和双击重置的列边界手柄。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/table_layout.dart#L143)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`TableColumnResizer`。

## 回调

`columns`、`widths`、`onResize`、`onResizeEnd`、`onReset` 和 `child` 必传。只有边界两侧列都可调整时才创建手柄。拖动时回调边界下标和已按阅读方向校正的增量，结束时调用 `onResizeEnd`，双击调用 `onReset`。手柄只在悬停或拖动时显示细线。

```dart
prism.TableColumnResizer(
  columns: columns,
  widths: widths,
  onResize: (boundary, delta) => setState(() => overrides =
      prism.resizedTableColumns(columns, widths, overrides, boundary, delta)),
  onResizeEnd: persistWidths,
  onReset: resetWidths,
  child: tableBody,
)
```
