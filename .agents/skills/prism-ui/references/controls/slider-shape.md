# SliderShape

为 Prism 滑块定义尺寸、拇指内缩和绘制接口。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/slider.dart#L11)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`SliderShape`。

## 实现契约
实现 `height`、`thumbInset` 和 `paint`。绘制参数包含归一化值、激活动画进度、启用状态、分段数及阅读方向。`thumbInset` 表示轨道两端拇指中心的停止距离。将实现传给 `Slider.shape` 可完全替换默认绘制。
