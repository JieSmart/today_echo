# Tooltip

在指针悬停或触发手势时显示短文本提示。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/tooltip.dart#L8)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`
图标另需：`import 'package:prism_ui/icons/icons.dart' as icons;`

公开入口：`Tooltip`。

## 参数和行为
必需 `message`、`child`。空消息直接返回子控件。`triggerMode` 默认 `longPress`，也可选 Flutter 的其他提示触发模式；`preferBelow` 控制优先出现位置，布局会在空间不足时改放另一侧。默认把提示加入语义树，`excludeFromSemantics` 可排除。提示忽略指针命中，不会拦截子组件交互。

```dart
prism.Tooltip(
  message: '复制内容',
  child: prism.IconButton(onPressed: copy, icon: const icons.GlyphIcon(icons.Glyphs.copy)),
)
```

## 导入
与 Material `Tooltip` 同名，使用 `prism.Tooltip` 区分。显示样式、尺寸和平台字号由 Prism 主题与目标平台决定。
