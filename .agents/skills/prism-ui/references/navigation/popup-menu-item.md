# PopupMenuItem

描述 popup 菜单中的动作、勾选项或子菜单项目。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/popup.dart#L1822)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`
图标另需：`import 'package:prism_ui/icons/icons.dart' as icons;`

公开入口：`PopupMenuItem`。

## 参数

`label` 必填，`subtitle` 和 `glyph` 可补充说明与图标，`onPressed` 执行动作，`danger` 标识危险项，`checked` 可设置勾选状态。`keepsOpen` 为 true 时执行后菜单保持打开并切换勾选状态。`section` 开始一个分组，`subItems` 提供嵌套子菜单。

```dart
prism.PopupMenuItem(label: '复制链接', glyph: icons.Glyphs.copy, onPressed: copy)
```
