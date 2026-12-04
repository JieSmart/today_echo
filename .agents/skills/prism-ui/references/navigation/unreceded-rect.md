# unrecededRect

根据覆盖进度将退让页面矩形反推回原始坐标。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/page_transition.dart#L71)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`unrecededRect`。

## 参数

参数与 [`recededRect`](receded-rect.md) 相同。返回值使用相反缩放，可在退让变换后的坐标中恢复页面原矩形。

```dart
final rect = prism.unrecededRect(paintedRect, viewportSize, covered);
```
