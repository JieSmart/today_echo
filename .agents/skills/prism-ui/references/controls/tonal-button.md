# TonalButton

在抬高表面上呈现带标签和可选图标的次级填充操作。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/button.dart#L359)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`
图标另需：`import 'package:prism_ui/icons/icons.dart' as icons;`

公开入口：`TonalButton`。

## 用法
`label` 与 `onPressed` 必需，`glyph` 可选，`size` 默认为 `section`。`onPressed` 为 `null` 时按钮禁用并停止弹压反馈。该按钮适合为页面主任务之外的操作提供清晰入口。

```dart
prism.TonalButton(
  glyph: icons.Glyphs.pin,
  label: '归档',
  onPressed: archive,
)
```

## 环境
按钮使用 Prism 的 [`Theme`](../foundation/theme.md)、颜色方案、形状与 [`TonalButtonTheme`](tonal-button-theme.md)。子树处于 Goo 表面时会采用相应填充处理。
