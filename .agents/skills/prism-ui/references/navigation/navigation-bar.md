# NavigationBar

为窗口标签提供固定高度的底部导航栏。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/navigation_bar.dart#L16)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`
图标另需：`import 'package:prism_ui/icons/icons.dart' as icons;`

公开入口：`NavigationBar`。

## 参数

`destinations` 是目的地列表，`selectedIndex` 指定选中项，`onDestinationSelected` 接收用户选择的索引。所有项目等宽排列。通常用于浮动 dock 已关闭的窗口布局。

```dart
prism.NavigationBar(
  destinations: const [
    prism.NavigationDestination(icon: icons.GlyphIcon(icons.Glyphs.pin), label: '首页'),
    prism.NavigationDestination(icon: icons.GlyphIcon(icons.Glyphs.more), label: '设置'),
  ],
  selectedIndex: index,
  onDestinationSelected: selectTab,
)
```
