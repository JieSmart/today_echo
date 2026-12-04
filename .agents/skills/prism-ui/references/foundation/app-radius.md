# AppRadius

构建预设或按边分配的 BorderRadius

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/shape.dart#L29)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`AppRadius.all`、`AppRadius.top`、`AppRadius.vertical`。

## 用法

预设覆盖 `none` 至 `xxl` 及 `full`。`all(corner)` 生成四角同值，`top(corner)` 仅圆顶部，`vertical(top:, bottom:)` 分别配置上下边。单位为逻辑像素。

```dart
final radius = prism.AppRadius.vertical(top: prism.AppCorner.lg);
```
