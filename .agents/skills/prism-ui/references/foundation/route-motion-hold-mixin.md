# RouteMotionHoldMixin

将页面刷新合并到 route 转场和交互结束后执行

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/route_motion_hold.dart#L63)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 用法

混入 `State<T>`。调用 `updateWhenRouteSettled(callback)` 在 route 移动时保存最新更新，待 push、pop、覆盖、揭开或拖回结束再执行。`showFirstContent(callback)` 允许 ArrivalHold 将进入动画维持在 0 时先展示首屏内容。

```dart
class _PageState extends State<Page> with prism.RouteMotionHoldMixin<Page> {
  void refresh() => updateWhenRouteSettled(loadLatest);
}
```
