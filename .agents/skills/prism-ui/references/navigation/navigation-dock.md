# NavigationDock

将浮动导航栏安置在页面底部并提供阴影区、底部安全间距和触控扩展。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/navigation_dock.dart#L311)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`NavigationDock`、`NavigationDock.heightOf`、`NavigationDock.insetOf`。

## 参数

`destinations`、`selectedIndex` 与 `onSelected` 分别提供项目、当前索引和选择回调。`heightOf(context)` 返回含标签缩放的栏高，`insetOf(context)` 返回正文应在底部保留的滚动空间。

```dart
prism.NavigationDock(
  destinations: destinations,
  selectedIndex: index,
  onSelected: selectTab,
)
```
