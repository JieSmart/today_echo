# FloatingBarScope

发布浮动应用栏压入正文的高度

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/inherited.dart#L74)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`FloatingBarScope`、`FloatingBarScope.of`。

## 参数与读取

传入 `inset`。`of(context)` 在没有祖先时返回 null，`BuildContext.appBarInset` 会据此采用浮动栏高度或页面默认栏尺寸。
