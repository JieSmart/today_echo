# SheetDismissScope

允许 sheet 内容接管拖离或点按外部的关闭决策

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/inherited.dart#L206)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`SheetDismissScope`、`SheetDismissScope.of`。

## 参数与读取

传入 `ValueNotifier<SheetDismissHandler?>` 与 `child`。`of(context)` 以非依赖读取取得 notifier，消费者自行监听值。
