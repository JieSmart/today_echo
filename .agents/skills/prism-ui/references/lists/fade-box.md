# FadeBox

在共享位置淡入新子组件并淡出旧子组件。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/fade_box.dart#L8)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`FadeBox`。

## 触发方式

必传 `child`，`alignment` 默认居中。切换子组件的类型或键即可播放过渡，同类型同键会原位更新。组件在减少动态效果时使用零时长，并向页面级 [`ActivityIndicator`](activity-indicator.md) 传递 [`ActivityPresence`](activity-presence.md)。

```dart
prism.FadeBox(child: Text(statusLabel, key: ValueKey(statusLabel)))
```
