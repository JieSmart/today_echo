# tableColumnWidths

根据固定宽度、弹性权重和临时覆盖计算各列宽度。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/table_layout.dart#L26)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`tableColumnWidths`。

## 计算规则

传入列定义和表格 `width`，可选 `overrides` 按列 `id` 保存拖动后的宽度。没有覆盖，或剩余宽度足够让每个弹性列达到 [`tableColumnMinWidth`](table-column-min-width.md) 时，剩余空间按 `flex` 分配。窗口更窄时，所有自然宽度按比例缩放以填满表格。返回列表顺序与 `columns` 相同。

```dart
final widths = prism.tableColumnWidths(columns, availableWidth, overrides);
```
