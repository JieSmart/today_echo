# BackLayerScope

使用当前路由的 LocalHistoryEntry 将返回动作变成局部后退操作。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/pop_scope.dart#L57)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`BackLayerScope`。

## 参数和行为

`onBack` 接收该历史层被返回键移除时的回调，`child` 是覆盖层内容。页面变为非活动状态时也触发后退并解除历史项。`schedulePostFrameCallback` 仅供测试注入。
