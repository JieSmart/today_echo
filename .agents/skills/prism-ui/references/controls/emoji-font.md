# EmojiFont

为子树中匹配指定模式的 Emoji 文本切换字体。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/text.dart#L139)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`EmojiFont`、`EmojiFont.of`。

## 参数与继承
必需 `family`、正则或其他 `Pattern` 类型的 `pattern` 和 `child`。`of(context)` 返回最近实例，没有祖先则为 `null`。仅匹配部分采用指定字体，其余片段沿用文字自身字体。

```dart
prism.EmojiFont(
  family: 'EmojiFallback',
  pattern: RegExp(r'[\u{1F300}-\u{1FAFF}]', unicode: true),
  child: const prism.EmojiText('今日晴朗 ☀️'),
)
```
