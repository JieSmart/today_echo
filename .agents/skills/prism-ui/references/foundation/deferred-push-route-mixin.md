# DeferredPushRouteMixin

将 TransitionRoute 的进入动画推迟到首帧之后启动

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/deferred_push.dart#L12)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 用法

混入自定义 `TransitionRoute<T>` 子类，通常由应用自定义 navigator route 使用。它通过 route navigator 的 ticker 捕获首帧并让 [`ArrivalHold`](arrival-hold.md) 暂停动画，因此需要 route 已安装到 navigator 且 ticker 可用。

```dart
class AppPageRoute<T> extends PageRoute<T> with prism.DeferredPushRouteMixin<T> {
  // Route transition implementation
}
```
