# rootNavigatorKey

包级默认根 NavigatorState 键。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/navigator.dart#L12)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 用途

应用可将其传给 `PrismApp.navigatorKey`，以便在没有局部 BuildContext 的位置访问根导航状态。若有多个应用实例，应使用各自独立的 GlobalKey。
