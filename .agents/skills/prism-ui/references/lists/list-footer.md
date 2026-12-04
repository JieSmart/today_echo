# ListFooter

在区段末尾显示一行说明文字。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/list.dart#L128)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`ListFooter`。

## 内容

`text` 必传，组件按列表说明文字样式绘制，左右各留 16 个逻辑像素并受文本缩放影响。用于 [`generateSection`](generate-section.md)、[`generateSliverSection`](generate-sliver-section.md) 或自定义区段的尾部。

```dart
prism.ListFooter(text: '已显示全部项目')
```
