# TonalButtonGroup

将多个按钮组合到同一填充胶囊背景中，并提供组内悬停指示。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/button.dart#L78)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`
图标另需：`import 'package:prism_ui/icons/icons.dart' as icons;`

公开入口：`TonalButtonGroup`。

## 用法
`children` 按顺序排列在一行，`size` 默认是 `bar`。将 Prism [`IconButton`](icon-button.md) 放入其中，它会读取组提供的主题尺寸和样式。多个子项时，鼠标悬停胶囊在项目间滑动；触摸设备不触发悬停指示。组继承当前玻璃表面设置，在 Goo 表面下使用对应的 Goo 面板。

```dart
prism.TonalButtonGroup(
  size: prism.TonalButtonSize.section,
  children: [
    prism.IconButton(onPressed: previous, icon: const icons.GlyphIcon(icons.Glyphs.chevronBack)),
    prism.IconButton(onPressed: next, icon: const icons.GlyphIcon(icons.Glyphs.chevronForward)),
  ],
)
```

## 状态
分组自己持有指针编号与悬停动画，业务选择状态仍应由父级持有。测试验证组内图标按钮在 Goo 表面下共用面板且不额外创建 LiquidGlass。
