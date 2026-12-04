# riseAndFall

计算先升后降的峰形动画值

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/motion.dart#L61)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`riseAndFall`。

## 参数与用法

`time <= 0` 时返回 0，正时间以 `peak` 决定峰值位置、`sharpness` 决定形状。用于 droplet 等需形成单峰的动效。
