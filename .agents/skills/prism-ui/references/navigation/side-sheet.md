# SideSheet

绘制侧边 sheet 表面并调用 builder 构建内容。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/side_sheet.dart#L25)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`SideSheet`、`SideSheet.createAnimationController`。

## 参数

`builder` 接收 sheet 上下文，`backgroundColor` 可指定表面色。静态 `createAnimationController(vsync)` 创建 300 毫秒进入、200 毫秒退出的控制器。
