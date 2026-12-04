# SheetPagesNavigator

标识只承载某个 sheet 内部页面的嵌套 Navigator。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/sheet_navigator.dart#L4)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`SheetPagesNavigator`。

## 用途

每个 sheet 用它持有分页路由，使页面 push 不会另开一层 sheet。可通过 `isSheetPage(context)` 判断上下文是否属于其中。
