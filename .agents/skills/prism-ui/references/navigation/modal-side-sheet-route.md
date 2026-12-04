# ModalSideSheetRoute

侧边弹出路由，支持拖动返回、点遮罩关闭和无障碍遮罩语义。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/side_sheet.dart#L309)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`ModalSideSheetRoute`。

## 配置

`builder` 构建内容。`backgroundColor` 指 sheet 表面，`modalBarrierColor` 未设置时采用默认遮罩，`barrierLabel` 与 `barrierOnTapHint` 用于无障碍语义。route 默认可由遮罩关闭，宽度限制为视图的 40% 并在 360 到 560 逻辑像素间约束。
