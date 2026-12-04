# SheetScrollScope

向 sheet 页面提供专属滚动控制器工厂

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/inherited.dart#L227)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`SheetScrollScope`、`SheetScrollScope.of`。

## 参数与读取

传入 `createController` 工厂与 `child`。`of(context)` 返回可空工厂，[`sheetScrollController`](sheet-scroll-controller-function.md) 在缺少 scope 时也会返回普通页面控制器。
