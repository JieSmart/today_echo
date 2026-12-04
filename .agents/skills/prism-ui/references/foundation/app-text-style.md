# AppTextStyle

定义接近 iOS Dynamic Type 的应用文字层级

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/typography.dart#L7)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

枚举值：`display`、`largeTitle`、`title1`、`pageTitle`、`title2`、`title3`、`headline`、`body`、`callout`、`subheadline`、`footnote`、`caption1`、`caption2`。

## 层级与用法

枚举由 `display`、`largeTitle`、`title1`、`pageTitle`、`title2`、`title3`、`headline`、`body`、`callout`、`subheadline`、`footnote`、`caption1` 和 `caption2` 组成。每级含字号、行高、常规字重及强调字重。`of(context, emphasized:)` 依据字号选主题的 display 或 body 基底，再设字号、行高、字重和零字距。

`emphasis` 用于已按正文字号排好的文字 span，只覆盖字重。`custom` 接受 `size`、`leading` 与可选 `weight`，用于按图形尺寸定制文字。

```dart
final style = prism.AppTextStyle.body.of(context, emphasized: true);
```
