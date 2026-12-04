# initialPixelsFromTop

将从阅读顶部开始的偏移转换为当前滚动方向的初始像素。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/scroll_behavior.dart#L196)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`initialPixelsFromTop`。

## 反向列表

传入 `ScrollContext` 和 `initialScrollOffset`。普通方向原样返回。方向为 `AxisDirection.up` 时要求偏移为零并返回 `double.maxFinite`，让反向列表首帧在末端布局后再校正。常用于自定义滚动位置的 `initialPixels`。

```dart
initialPixels: prism.initialPixelsFromTop(context, initialOffset)
```
