# RootPage

创建不自行过渡的 Navigator 首页面，由后续卡片路由驱动其退让效果。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/navigator.dart#L141)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`RootPage`。

## 用途

用于声明式 Navigator 的根页，传入 `child`，并可用 `key`、`name` 标识页面。路由持久保留，转场时由上层路由的 delegated transition 决定表现。

```dart
prism.RootPage(child: const HomePage(), name: 'home')
```
