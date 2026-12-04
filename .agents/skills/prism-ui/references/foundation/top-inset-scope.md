# TopInsetScope

覆盖页面正文需避让的顶部 inset

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/inherited.dart#L58)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`TopInsetScope`、`TopInsetScope.of`。

## 参数与读取

传入可空 `inset`，空值表示没有覆盖。`of(context)` 返回最近值，`contentTopPadding` 会优先采用它。
