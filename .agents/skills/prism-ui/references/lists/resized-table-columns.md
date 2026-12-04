# resizedTableColumns

根据边界拖动增量生成下一组表格列宽度覆盖。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/table_layout.dart#L62)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`resizedTableColumns`。

## 拖动方向

传入列定义、当前 `widths`、已有 `overrides`、边界下标和 `delta`。正增量先从边界右侧可调整列逐个扣除空间，扣到最小宽度后继续向右，剩余部分加到边界左列。负增量从边界左列扣除并给相邻右列。返回值只记录发生变化的列并保留已有覆盖。

```dart
final nextOverrides = prism.resizedTableColumns(
  columns, widths, overrides, boundary, dragDelta,
);
```
