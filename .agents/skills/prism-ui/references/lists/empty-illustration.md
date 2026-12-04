# EmptyIllustration

绘制带随机几何形状、强调标记和图标的空状态插画。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/null_status.dart#L334)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`EmptyIllustration`、`EmptyIllustration.dimensionOf`。

## 尺寸与类型

`type` 和 `dimension` 必传。`dimensionOf(context)` 在紧凑高度下返回 `120`，其他情况返回 `160`。同一个状态对象会保留随机选择的形状、布局和入场编排，避免重建时跳变。`type.isError` 决定使用错误色，减少动态效果时直接绘制最终画面。

```dart
prism.EmptyIllustration(
  type: prism.Illustration.search,
  dimension: prism.EmptyIllustration.dimensionOf(context),
)
```
