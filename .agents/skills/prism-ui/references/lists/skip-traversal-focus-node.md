# SkipTraversalFocusNode

将指定焦点节点移出常规焦点遍历路径。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/card.dart#L263)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 管理方式

节点的 `skipTraversal` 恒为 `true`，仍可在可请求焦点时通过 `requestFocus()` 激活。用它标记 `Card(enterActionsOnRight: true)` 中需要显式进入的按钮，保存在宿主状态中并在销毁时释放。见 [`Card`](card.md)。
