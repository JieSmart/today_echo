# whenRouteSettled

等待当前页面以及包住它的 sheet 路由全部停止转场。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/navigator.dart#L90)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`whenRouteSettled`。

## 用途

适合在页面动画完成后执行测量或开始依赖稳定布局的工作。等待期间若页面被移除，底层路由按当前存活状态处理。

```dart
await prism.whenRouteSettled(context);
```
