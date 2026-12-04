# FocusRing

在子树获得焦点时沿指定轮廓绘制聚焦环

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/surface.dart#L142)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`FocusRing`。

## 参数与用法

需要 `OutlinedBorder shape` 和 `child`，`standsOff` 默认 false。适合自绘墨水区域或不由按钮本身绘制焦点框的控件。

```dart
prism.FocusRing(
  shape: prism.AppShape.md,
  child: const CustomControl(),
)
```
