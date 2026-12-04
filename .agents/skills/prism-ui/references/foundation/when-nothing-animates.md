# whenNothingAnimates

等待调度器短暂没有活动 ticker

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/route_motion_hold.dart#L235)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`whenNothingAnimates`。

## 参数与边界

可通过 `besides` 忽略调用方自己运行的 ticker 数。最多等待 500 毫秒，遇到持续动画后会放弃等待。
