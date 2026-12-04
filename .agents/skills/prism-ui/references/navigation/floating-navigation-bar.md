# FloatingNavigationBar

展示带弹性选择镜片的浮动目的地栏，并支持拖动选择。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/navigation_dock.dart#L874)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`FloatingNavigationBar`。

## 参数

`destinations` 提供 [`NavigationDockDestination`](navigation-dock-destination.md) 列表，`selectedIndex` 是外部受控的当前索引，`onSelected` 接收点击或拖动释放后的索引。通常由 [`NavigationDock`](navigation-dock.md) 包装以获得浮动位置及安全区处理。

```dart
prism.FloatingNavigationBar(
  destinations: destinations,
  selectedIndex: index,
  onSelected: selectTab,
)
```
