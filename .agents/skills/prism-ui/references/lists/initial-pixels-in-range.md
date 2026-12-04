# InitialPixelsInRange

首次应用内容尺寸时把初始像素校正到滚动范围内。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/scroll_behavior.dart#L208)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 混入

与自定义 `ScrollPosition` 混用。若首帧已有像素但超出新得到的最小或最大范围，先调用 `correctPixels` 并返回 `false`，下一轮再提交内容尺寸。后续布局沿用父类逻辑。配合 [`initialPixelsFromTop`](initial-pixels-from-top.md) 处理反向或延迟确定尺寸的列表。
