# Illustration

定义空状态插画使用的图形和错误色状态。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/null_status.dart#L21)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 实现约束

这是一个抽象接口，必须提供 `glyph` 和 `isError`。当前内置 `Illustration.search` 用于无搜索结果场景。自定义实现可以使用其他 [`Glyph`](../foundation/glyph.md)，错误状态会让 [`EmptyIllustration`](empty-illustration.md) 选择主题错误色。

```dart
const illustration = prism.Illustration.search;
```
