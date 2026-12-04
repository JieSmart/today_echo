# ItemPosition

表示列表项处于首尾、中间或唯一位置

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/item_position.dart#L1)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

枚举值：`start`、`middle`、`end`、`startAndEnd`。

## 用法

成员为 `start`、`middle`、`end` 和 `startAndEnd`。`ItemPosition.get(index, length)` 会为长度为 1 的列表返回 `startAndEnd`，否则按首末索引返回位置。调用时应保证索引与长度描述同一列表。
