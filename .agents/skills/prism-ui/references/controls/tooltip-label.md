# TooltipLabel

对可能省略的标签在完整文字提示中显示全文。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/text.dart#L117)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`TooltipLabel`。

## 参数
位置参数 `text` 必需，样式可选，`maxLines` 默认 2。用省略号截断；确认确实被截断后才支持长按查看完整字符串。

```dart
prism.TooltipLabel('一段较长的说明文字', maxLines: 1)
```
