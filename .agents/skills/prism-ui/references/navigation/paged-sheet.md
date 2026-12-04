# PagedSheet

将子 Navigator 包装成带表面、裁切和内容自适应尺寸的分页 sheet。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/paged_sheet.dart#L106)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`PagedSheet`。

## 用途

`child` 通常为 [`SheetPagesNavigator`](sheet-pages-navigator.md) 或嵌套 Navigator。需处于 [`SheetProvider`](../foundation/sheet-provider.md) 环境中以取得 sheet 类型。底部 sheet 会裁切圆角并显示固定拖动把手。
