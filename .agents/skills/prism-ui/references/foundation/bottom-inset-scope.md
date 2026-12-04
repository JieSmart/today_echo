# BottomInsetScope

提供页面底部浮层占用的附加避让距离

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/inherited.dart#L29)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`BottomInsetScope`、`BottomInsetScope.of`。

## 参数与读取

传入逻辑像素 `inset`。`of(context)` 缺省为 0，`BuildContext.bottomInset` 会再加上系统底部 padding。`dockedSearchHeight`、`dockedSearchMargin` 和 `dockedSearchInset` 是停靠搜索框的尺寸常量。
