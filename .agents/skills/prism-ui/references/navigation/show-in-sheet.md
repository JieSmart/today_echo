# showInSheet

在当前 sheet 内推入一页，其他上下文则打开新的 sheet。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/paged_sheet.dart#L147)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`showInSheet<T>`。

## 路由选择

在 [`SheetPagesNavigator`](sheet-pages-navigator.md) 页面调用时 push [`PagedSheetRoute`](paged-sheet-route.md)，关闭返回值送回调用者。在普通页面调用则交给 [`showSheet`](show-sheet.md) 按移动或桌面视图开 sheet。普通关闭结果为 null。

```dart
final result = await prism.showInSheet<bool>(context, builder: (_) => const EditPage());
```
