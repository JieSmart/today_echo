# NavigationDestination

提供底部导航栏目的图标和可见标签。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/navigation_bar.dart#L8)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`
图标另需：`import 'package:prism_ui/icons/icons.dart' as icons;`

公开入口：`NavigationDestination`。

## 用途

由 [`NavigationBar`](navigation-bar.md) 展示。图标是 Widget，标签是本地化后的字符串。

```dart
const prism.NavigationDestination(icon: icons.GlyphIcon(icons.Glyphs.pin), label: '首页')
```
