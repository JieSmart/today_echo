# ScrollToEndBox

监听滚动方向和结束事件以维护跟随列表末尾的状态。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/scroll.dart#L718)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`ScrollToEndBox`。

## 跟随逻辑

必传 `controller` 和 `child`。`enable` 默认为真，开启时在启用后的下一帧跳到末尾，并在用户向前滚动或停止在非末尾位置时调用 `onCancelToEnd`。关闭时，滚动回到末尾会调用 `onResumeToEnd`。嵌套深度不为零的滚动通知会忽略。

```dart
prism.ScrollToEndBox(
  controller: controller,
  enable: followsNewest,
  onCancelToEnd: stopFollowing,
  onResumeToEnd: resumeFollowing,
  child: feed,
)
```
