# PageActivityScope

向子树标记当前页面是否活跃

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/inherited.dart#L7)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`PageActivityScope`、`PageActivityScope.isActiveOf`。

## 参数与读取

包装时传入 `isActive` 和 `child`。`isActiveOf(context)` 监听值变化，未找到 scope 时视为活跃。
