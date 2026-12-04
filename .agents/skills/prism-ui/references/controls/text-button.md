# TextButton

提供透明底色的文字操作按钮。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/common_button.dart#L429)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`
图标另需：`import 'package:prism_ui/icons/icons.dart' as icons;`

公开入口：`TextButton`、`TextButton.icon`。

## 用法
`onPressed` 与 `child` 必需，`style` 可覆盖布局和外观。`.icon` 构造器接受前置 `icon` 与 `label`。默认采用 Prism Material 3 尺寸和颜色，按压反馈使用 Prism 表面样式。文字缩放增大时内边距会相应收紧。

```dart
prism.TextButton.icon(
  onPressed: cancel,
  icon: const icons.GlyphIcon(icons.Glyphs.close),
  label: const Text('取消'),
)
```

## 导入
与 Flutter Material 的 `TextButton` 同名。应使用 Prism 前缀，防止错误地实例化 Material 实现。
