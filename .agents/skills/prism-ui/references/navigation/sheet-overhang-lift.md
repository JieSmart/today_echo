# SheetOverhangLift

将子项向上平移以避开拖到最短 detent 以下的 sheet 悬垂区。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/sheet_header.dart#L184)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`SheetOverhangLift`。

## 环境

读取祖先 sheet 的 overhang 监听器，适合固定在底部的 footer。单独使用时需位于 sheet 提供的 overhang scope 内。
