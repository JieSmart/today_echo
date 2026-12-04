# InputDecoration

配置输入框提示、图标、填色、错误说明、计数和边框。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/text_field.dart#L33)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`
图标另需：`import 'package:prism_ui/icons/icons.dart' as icons;`

公开入口：`InputDecoration`、`InputDecoration.collapsed`。

## 常用字段
`hint`/`hintText`、`helperText`、`error`/`errorText`、`counter`/`counterText` 分别支持 Widget 或文字形式。`prefix`/`suffix` 与 `prefixIcon`/`suffixIcon` 是输入内容前后的文本内容和图标位置。`constraints` 限定装饰整体尺寸，包括底部说明和计数；`contentPadding`、`isDense`、`isCollapsed` 控制布局；`filled`、`fillColor`、`hoverColor` 控制底色。六类状态边框包括通用、启用、禁用、聚焦、错误和聚焦错误。

## 构造与合并
普通构造器默认启用。`.collapsed` 要求 `hintText`，同时关闭 helper/error/counter/affix 和图标字段，将 padding 设为零，并启用折叠布局。`copyWith` 复制并覆盖传入的非空字段；因此不能用 `null` 清除已设置字段。`applyDefaults(theme)` 用当前装饰已有值覆盖主题值。

```dart
const prism.InputDecoration(
  hintText: '邮箱地址',
  helperText: '仅用于发送收据',
  prefixIcon: icons.GlyphIcon(icons.Glyphs.search),
  filled: true,
)
```

## 输入边框
使用 Prism 的 [`InputBorder`](input-border.md)。`prism_ui.dart` 会转导 `input_border.dart`，显式别名便于同 `material.InputDecoration` 一起使用。
