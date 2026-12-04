# EditMenuRoute

为文本选择区域打开胶囊式编辑菜单及其展开卡片。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/edit_menu.dart#L57)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`EditMenuRoute`。

## 参数和生命周期

`items` 是 PopupMenuItem 的 ValueListenable，`selection` 是 navigator 坐标中的选择矩形监听器，`barrierLabel` 用于无障碍语义，`elevated` 表示菜单从提升表面打开。选择某项只执行其回调，菜单所有者负责 pop route 或更新 items 和 selection 以维持显示。route 不主动申请焦点。

```dart
Navigator.of(context).push(prism.EditMenuRoute(
  items: menuItems,
  selection: selectionRect,
  barrierLabel: prism.UiLocalizations.of(context).close,
))
```
