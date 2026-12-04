# generateGroup

将一组行垂直排列并为每行提供分组位置信息。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/list.dart#L154)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`generateGroup`。

## 行位置

传入 `Iterable<Widget> items`。结果为横向拉伸的 `Column`，每个子项包在 [`ItemPositionProvider`](../foundation/item-position-provider.md) 中并得到首行、中间行、末行或单行位置。分组圆角和分隔线组件会读取该位置。

```dart
generateGroup(rows)
```
