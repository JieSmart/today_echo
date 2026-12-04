# TextSelectionMenu

将编辑或区域选择命令呈现为 Prism 的触控编辑菜单或桌面弹出菜单。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/text_selection_menu.dart#L17)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`TextSelectionMenu`、`TextSelectionMenu.editableText`、`TextSelectionMenu.selectableRegion`。

## 默认构建器
可直接用作 `TextField.contextMenuBuilder` 的 `editableText`，以及 `SelectionArea.contextMenuBuilder` 的 `selectableRegion`。编辑文本菜单会按平台补充“选词”和“全选”操作；桌面右键弹出菜单，触控平台在选区附近显示编辑菜单。控件监听选区和菜单项变化以更新当前路由。

```dart
prism.TextField(contextMenuBuilder: prism.TextSelectionMenu.editableText)
```

## 直接构造
需提供 `owner`、`anchors`、`buttonItems`。这是用于实现上下文菜单集成的低阶接口，一般优先采用上述静态构建器。需要导航器和 [`UiLocalizations`](../foundation/ui-localizations.md)；菜单为空或找不到导航器时不推送路由。
