# EntryTransition

让单个列表条目从顶部展开或收拢并改变透明度。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/animated_entries.dart#L132)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`EntryTransition`。

## 进度与交互

必传 `animation` 和 `child`。动画值从 `0` 到 `1` 控制高度，透明度在后半段上升。传 `null` 直接显示完整条目。`leaving` 默认 `false`，置为 `true` 时退出条目会忽略指针事件。可配合 [`EntryTransitions`](entry-transitions.md) 提供进度。

```dart
prism.EntryTransition(animation: progress, leaving: removing, child: row)
```
