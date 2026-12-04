# EmojiText

按继承的 Emoji 字体渲染字符串，并支持宽度测量。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/text.dart#L158)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`EmojiText`、`EmojiText.widthOf`。

## 参数
字符串 `text` 必需，可设样式、最大行数及溢出方式，默认溢出裁剪。只有当前 [`EmojiFont`](emoji-font.md) 存在时才会按匹配模式切分文字。`widthOf(context, text, style)` 在当前方向、文字缩放、本地化和粗体辅助设置下测量单行内在宽度。

```dart
const prism.EmojiText('新消息 🔔', maxLines: 1, overflow: TextOverflow.ellipsis)
```

```dart
final width = prism.EmojiText.widthOf(context, '新消息 🔔', style);
```
