# isTouchPlatform

判断目标平台是否按触摸平台处理滚动条策略。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/scroll_behavior.dart#L9)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`isTouchPlatform`。

## 返回值

Android、iOS 和 Fuchsia 返回 `true`，Linux、macOS 和 Windows 返回 `false`。可用于自定义滚动行为或在提示中预留手指操作空间。

```dart
final touch = prism.isTouchPlatform(prism.Theme.of(context).platform);
```
