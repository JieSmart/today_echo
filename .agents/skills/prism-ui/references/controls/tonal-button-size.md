# TonalButtonSize

定义成组圆形按钮的尺寸预设。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/button.dart#L50)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

枚举值：`bar`、`docked`、`section`、`compact`。

## 成员
`bar`、`docked`、`section`、`compact` 分别提供按钮尺寸及图标尺寸。`docked` 的按钮高度与底部停靠搜索栏高度一致，其余预设为 44、36、32 逻辑像素高，图标为 24 或 20。

## 用法
```dart
prism.TonalButtonTheme(
  size: prism.TonalButtonSize.compact,
  child: controls,
)
```
