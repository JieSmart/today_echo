# gooPairOutline

计算一块圆角面板与胶囊融合后的轮廓

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/goo.dart#L342)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`gooPairOutline`。

## 参数与用法

接收面板矩形 `a`、面板角半径、胶囊矩形 `b`、融合距离 `blend`，可用 `coarse` 选择较粗的边界近似。二者相离时会根据融合深度返回单独形状或并集路径。
