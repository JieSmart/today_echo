# SheetCornersScope

在子树中共享动态 sheet 圆角监听器。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/sheet.dart#L79)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`SheetCornersScope`、`SheetCornersScope.maybeOf`。

## 用途

提供 `corners` ValueListenable。通过 `maybeOf(context)` 获取当前圆角值，环境不存在时返回 null。主要由 sheet 页面转场自动读取。
