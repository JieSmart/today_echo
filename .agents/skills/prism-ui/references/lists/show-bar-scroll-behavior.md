# ShowBarScrollBehavior

在基础滚动策略上强制显示滚动条。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/scroll_behavior.dart#L94)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`ShowBarScrollBehavior`。

## 使用

可选 `scrollbarPadding`，无论平台都返回显示滚动条。其余设备和过滚行为沿用 [`BaseScrollBehavior`](base-scroll-behavior.md)。需要在触摸设备上提供明确滚动条时使用。

```dart
ScrollConfiguration(
  behavior: const prism.ShowBarScrollBehavior(scrollbarPadding: EdgeInsets.all(4)),
  child: content,
)
```
