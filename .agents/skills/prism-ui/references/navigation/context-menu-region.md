# ContextMenuRegion

为一块内容添加触屏长按、鼠标右键和键盘菜单键上下文菜单。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/context_menu.dart#L22)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`ContextMenuRegion`。

## 参数与输入

`menuItems` 为空或空列表时禁用，`child` 是触发区域。触屏长按时菜单避开所在行，鼠标右键按位置打开，Context Menu 键或 Shift+F10 在行下方打开。启用遥控焦点后，长按选择键也会打开菜单。排序中的 SortableItem 会禁用上下文菜单。

```dart
prism.ContextMenuRegion(menuItems: actions, child: const FileRow())
```

## 本地化

打开菜单需要 `UiLocalizations.close` 作为无障碍关闭标签。
