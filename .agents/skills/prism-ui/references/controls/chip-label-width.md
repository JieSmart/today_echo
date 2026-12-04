# chipLabelWidth

测量与芯片标签相同字体的单行文字宽度。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/chip.dart#L208)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`chipLabelWidth`。

## 前置条件
需要最近的 [`MeasureScope`](../lists/measure-scope.md)，通常由 [`PrismApp`](../navigation/prism-app.md) 提供。单独挂载组件或调用测量函数时应放在该应用环境中。返回纯文字的测量宽度，不含 [`TonalChip`](tonal-chip.md) 自身水平 padding。

```dart
final labelWidth = prism.chipLabelWidth(context, '待处理');
```
