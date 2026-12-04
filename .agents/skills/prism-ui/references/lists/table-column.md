# TableColumn

描述表格列的标识、标题、宽度策略和对齐方式。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/table_layout.dart#L8)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`TableColumn`。

## 宽度约束

构造必传 `id` 和 `label`。固定列传 `width`，弹性列传正数 `flex`，两种方式必须恰好选择一种。`end` 为真时单元格靠阅读方向末端对齐，`resizable` 默认开启，设为假后该列不会参与相邻拖动的挤压。

```dart
const prism.TableColumn('name', '名称', flex: 1)
const prism.TableColumn('time', '时间', width: 120, end: true)
```
