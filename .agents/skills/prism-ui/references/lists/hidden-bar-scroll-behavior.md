# HiddenBarScrollBehavior

在基础滚动策略上强制隐藏滚动条。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/scroll_behavior.dart#L87)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`HiddenBarScrollBehavior`。

## 使用

无参数常量构造，继承 [`BaseScrollBehavior`](base-scroll-behavior.md) 的拖拽设备和过滚效果，仅覆盖 `showScrollbar` 返回 `false`。适用于页面已经有浮动滚动提示或需要无条轨道的区域。

```dart
ScrollConfiguration(
  behavior: const prism.HiddenBarScrollBehavior(),
  child: content,
)
```
