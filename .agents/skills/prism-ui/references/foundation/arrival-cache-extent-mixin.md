# ArrivalCacheExtentMixin

向 State 提供 route 到达期间使用的缓存范围

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/route_motion_hold.dart#L202)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 用法

混入 `State<T>` 并在列表构造时读取 `arrivalCacheExtent`。route 稳定且当前动画结束前它返回 0 像素缓存，之后返回 null。适合大量列表内容避免进入动画期间提前构建。
