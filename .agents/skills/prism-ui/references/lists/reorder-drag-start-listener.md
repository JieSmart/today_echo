# ReorderDragStartListener

让列表行从指针按下位置启动垂直重排手势。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/sortable.dart#L22)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`ReorderDragStartListener`。

## 手势设备

`index` 和 `child` 必传，`enabled` 默认开启。鼠标和轨迹板使用即时垂直多指拖动，触摸与其他设备使用延迟多指拖动，以便保留行内横向控制的命中机会。组件必须位于 `SliverReorderableList` 或 Prism 重排列表下方，启用时会向最近的列表请求拖拽。

```dart
prism.ReorderDragStartListener(
  index: index,
  child: row,
)
```
