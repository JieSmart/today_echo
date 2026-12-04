# AppCorner

提供应用通用的圆角半径常量和尺寸适配

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/shape.dart#L4)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`AppCorner.fit`。

## 用法

常量包含 `none`、`xs`、`sm`、`md`、`lg`、`xl`、`xxl`、`alert` 与 `full`。`fit(shortestSide)` 按短边三分之一限制选择不超过 `xxl` 的离散圆角，极窄尺寸会回到 `none`。

```dart
final corner = prism.AppCorner.fit(constraints.biggest.shortestSide);
```
