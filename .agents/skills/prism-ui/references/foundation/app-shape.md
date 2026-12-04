# AppShape

提供与应用圆角规范一致的轮廓形状

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/shape.dart#L67)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`AppShape.all`、`AppShape.top`、`AppShape.vertical`、`AppShape.of`。

## 用法

圆角预设为 superellipse 边框，另有 `circle` 与 `input`。`all`、`top`、`vertical`、`of(BorderRadius)` 可由半径或现有圆角构造边框。传入裁剪器或装饰前确认目标 API 接受 `OutlinedBorder`。

```dart
final shape = prism.AppShape.top(prism.AppCorner.lg);
```
