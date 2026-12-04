# FormSheetRoute

创建宽屏居中表单卡片 route，并支持弹窗式进出动画。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/form_sheet.dart#L19)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`FormSheetRoute`。

## 参数与约束

提供 `builder`、必需 `barrierColor` 与 `barrierLabel`，可选 `backgroundColor`。遮罩可关闭。实际宽度最多 440，高度最多 720，距离安全区域至少 40。供 [`showFormSheet`](show-form-sheet.md) 在非移动布局使用。
