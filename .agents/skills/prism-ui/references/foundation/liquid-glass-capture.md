# LiquidGlassCapture

表示最近一帧玻璃背景捕获及各 pane atlas 布局

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/liquid_glass_capture.dart#L26)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

声明位于 Dart `part` 文件 `liquid_glass_capture.dart`。使用上面的导入路径，不要直接导入该文件。

## 结构

记录包含快照数、保留 blur band 数以及 pane 列表。每项含 pane、atlas slot、放置矩形、缩放、层级和 atlas image。由 `LiquidGlassHost.debugLastCapture` 暴露，仅面向测试诊断。
