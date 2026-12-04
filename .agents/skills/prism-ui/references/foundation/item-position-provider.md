# ItemPositionProvider

在列表项子树中提供起始、中间或末尾位置

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/inherited.dart#L95)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`ItemPositionProvider`、`ItemPositionProvider.of`。

## 参数与读取

包装时传入 [`ItemPosition`](item-position.md) 与 `child`。`of(context)` 返回最近 provider 或 null，常用于列表分隔线、圆角和拖动代理的布局判断。
