# SnapSheetRoute

构造可拖拽、可叠放且支持内容滚动联动的弹出 sheet 路由。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/snap_sheet.dart#L62)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`SnapSheetRoute`。

## 参数与语义

`builder` 构建内容，`sheetBarrierColor`、`barrierLabel` 配置遮罩与无障碍关闭名称，`detents` 默认取 [`snapSheetDetents`](snap-sheet-detents.md)，`fitsContent` 为真时按内容决定高度。路由遮罩可关闭，内部 dismiss handler 可接管关闭请求。
