# TextStyleExtension

快速派生淡化文字和等宽数字样式

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/text_style.dart#L5)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 用法

`toLight` 与 `toLighter` 分别将已有颜色 alpha 调至 80% 与 60%，`toTabular` 加入 tabular figures 字体特性。若样式没有 color，淡化 getter 会保持 color 为空。
