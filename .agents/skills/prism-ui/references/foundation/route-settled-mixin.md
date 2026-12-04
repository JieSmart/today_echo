# RouteSettledMixin

在页面带入它的 route 完成进入后调用一次回调

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/route_motion_hold.dart#L156)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 实现

混入 `State<T>`，实现受保护的 `didSettleRoute()`。`routeSettled` 在首次稳定前为 false，settle 后置 true 并调用回调一次。dispose 前会检查 mounted。
