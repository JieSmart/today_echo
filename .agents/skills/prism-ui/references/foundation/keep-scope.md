# KeepScope

请求懒构建列表保留子树状态

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/keep_scope.dart#L3)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`KeepScope`。

## 用法

将 `child` 包裹在需要离屏后仍存活的列表项中。内部持续声明 `wantKeepAlive` 为 true，适合标签页或滚动页面中的短期状态。
