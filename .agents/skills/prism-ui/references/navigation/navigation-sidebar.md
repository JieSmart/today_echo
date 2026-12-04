# NavigationSidebar

构建可收缩为图标条或展开为标签列表的侧栏导航。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/sidebar.dart#L45)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`NavigationSidebar`。

## 参数与行为

`destinations`、`selectedIndex` 和 `onSelected` 描述导航项目及受控选择。`expanded` 控制当前展开态。提供 `onToggle` 时点击切换由宿主处理，可在原地展开。省略时使用覆盖内容的展开面板。`windowControls` 为窗口原生标题栏按钮预留左上区域。覆盖面板支持点击外部或 Escape 关闭，选择条目后也会关闭。

```dart
prism.NavigationSidebar(
  destinations: destinations,
  selectedIndex: index,
  expanded: expanded,
  onSelected: selectTab,
  onToggle: toggleSidebar,
)
```

## 本地化

内部展开切换 tooltip 使用 `UiLocalizations.showMore` 与 `showLess`，应用须注册 [`UiLocalizations`](../foundation/ui-localizations.md) 委托。
