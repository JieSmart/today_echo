# IconButton

提供带按压色调反馈的图标操作按钮。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/common_button.dart#L206)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`
图标另需：`import 'package:prism_ui/icons/icons.dart' as icons;`

公开入口：`IconButton`、`IconButton.filled`。

## 构造方式
普通构造器需要 `onPressed`、`icon`，可选 `selectedIcon`、`isSelected`、`tooltip`、尺寸、内边距和样式。`isSelected == true` 且提供 `selectedIcon` 时显示选中图标，并把 selected 状态传给样式。`IconButton.filled` 使用填充型默认色彩，不提供选中图标参数。回调为 `null` 时禁用。

```dart
prism.IconButton(
  tooltip: '收藏',
  isSelected: isFavorite,
  onPressed: toggleFavorite,
  icon: const icons.GlyphIcon(icons.Glyphs.pin),
  selectedIcon: const icons.GlyphIcon(icons.Glyphs.check),
)
```

## 默认表现与冲突
遵从 Prism [`Theme`](../foundation/theme.md) 的颜色方案，默认最小边长 40、图标 24，按压为色调反馈而非 Material 波纹。它与 `package:flutter/material.dart` 的 `IconButton` 同名，使用 `prism.IconButton` 或在 Flutter Material 导入中隐藏该标识符。
