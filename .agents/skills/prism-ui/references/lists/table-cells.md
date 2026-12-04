# TableCells

按计算好的列宽布置一行表格单元格。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/table_layout.dart#L102)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`TableCells`。

## 单元格参数

`columns`、`widths`、`height`、`inset` 和 `cells` 必传，`cells` 应与列数量对应。每个单元格占用相应宽度并添加左右内边距，`TableColumn.end` 决定开始或末端对齐。组件不负责表头、分隔线或滚动。

```dart
prism.TableCells(
  columns: columns,
  widths: widths,
  height: 48,
  inset: 8,
  cells: [for (final value in values) Text(value)],
)
```
