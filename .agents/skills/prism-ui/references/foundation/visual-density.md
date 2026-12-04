# VisualDensity

以四像素步长调整控件约束的紧凑程度

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/theme_data.dart#L35)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`VisualDensity`、`VisualDensity.clampMin`。

## 参数与用法

构造器的 `horizontal`、`vertical` 默认均为 0，`standard` 与 `compact` 可直接复用。`effectiveConstraints` 调整最小宽高并将结果限制到合法范围，最大约束保持不变。

```dart
final constraints = prism.VisualDensity.compact.effectiveConstraints(
  const BoxConstraints(minHeight: 48, maxHeight: 64),
);
```
