# FadeSlideEnterTransition

用外部动画驱动子组件淡入并滑到布局位置。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/fade_box.dart#L161)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`FadeSlideEnterTransition`。

## 动画参数

`animation` 必传，`child` 可选。`axis` 默认横向，`distance` 默认 `24` 个逻辑像素。正距离下横向从左侧出发，纵向从下方出发。透明度在进度的前四分之一内达到完整，位移继续减速到零。调用方负责控制动画与减少动态效果。

```dart
prism.FadeSlideEnterTransition(
  animation: entrance, axis: Axis.vertical, distance: 12, child: banner,
)
```
