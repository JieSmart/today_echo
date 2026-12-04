# FloatingFootBar

将浮动操作栏叠在正文底部，并为滚动内容增加避让空间。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/foot_bar.dart#L13)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`FloatingFootBar`。

## 参数

`bar` 是固定操作栏，`body` 是正文。底栏会采用 dock 的浮动表面或液态玻璃，并在系统底部安全区上方留出空间。

```dart
prism.FloatingFootBar(bar: const SearchBar(), body: const ResultsList())
```

## 本地化与环境

弹层关闭标签和侧栏展开提示依赖应用在 `PrismApp.localizationsDelegates` 注册 Prism 的 [`UiLocalizations`](../foundation/ui-localizations.md) 委托。[`showSheet`](show-sheet.md)、[`showFormSheet`](show-form-sheet.md)、[`showExtend`](show-extend.md) 与布局相关导航还要求调用上下文位于 Prism 所需的 ViewScope、主题和 Navigator 环境中。
