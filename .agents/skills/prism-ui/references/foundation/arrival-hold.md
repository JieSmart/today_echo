# ArrivalHold

在页面首次构建未就绪时暂缓路由进入动画

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/deferred_push.dart#L59)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`ArrivalHold`。

## 参数与边界

传入 `ready` 与 `child`。只有页面首次推入的首帧会登记 hold，设为 ready 或卸载时释放。路由最多等待 [`arrivalHoldLimit`](arrival-hold-limit.md)，其他帧更新不会重新延长 hold。

```dart
prism.ArrivalHold(ready: initialDataLoaded, child: page)
```
