# BaseScrollBehavior

统一拖拽设备、平台滚动条和过滚效果。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/scroll_behavior.dart#L18)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`BaseScrollBehavior`。

## 策略

可选 `scrollbarPadding` 传给桌面滚动条的轨道内边距。触摸平台默认隐藏滚动条，桌面平台为纵向滚动添加 `Scrollbar.ambient`。Android 使用拉伸过滚，Fuchsia 使用发光过滚，Apple 和桌面其他平台保留子组件本身。拖拽设备包含触摸、手写笔、轨迹板、鼠标和未知设备。

```dart
ScrollConfiguration(
  behavior: const prism.BaseScrollBehavior(),
  child: content,
)
```
