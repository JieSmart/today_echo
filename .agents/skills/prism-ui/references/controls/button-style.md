# ButtonStyle

描述 Prism 按钮的状态颜色、布局、形状和反馈策略。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/common_button.dart#L23)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`ButtonStyle`、`ButtonStyle.from`。

## 优先级
按钮自身 `style` 的非空属性优先，其次最近 [`ButtonTheme`](button-theme.md) 的对应样式，再其次各按钮的默认值。可直接构造属性，也可用 `ButtonStyle.from` 将启用与禁用颜色转换为按状态解析的属性。`merge(other)` 返回本对象优先、由 `other` 补齐空属性的新样式。

## 关键属性
包括前景、背景与覆盖色，文字样式、边框和形状，内边距与尺寸限制，图标尺寸、视觉密度、点击目标尺寸、`backgroundBuilder`、`pressLook` 及焦点环是否离开按钮边缘 `ringStandsOff`。`overlayColor` 在悬停状态解析出非透明色时会取代表面的悬停显示。

```dart
prism.FilledButton(
  style: const prism.ButtonStyle(
    shape: prism.AppShape.md,
    padding: EdgeInsets.symmetric(horizontal: 20),
  ),
  onPressed: save,
  child: const Text('保存'),
)
```

## 导入
这些按钮样式类型与 `material.ButtonStyle` 同名，推荐 `import 'package:prism_ui/prism_ui.dart' as prism`，避免裸导入引起歧义。`ButtonStyle`、`WidgetState` 和 `EdgeInsets` 等框架类型仍可从 Flutter 导入。
