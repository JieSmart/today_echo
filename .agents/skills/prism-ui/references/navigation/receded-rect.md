# recededRect

根据覆盖进度计算被卡片路由退让后的页面矩形。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/page_transition.dart#L68)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`recededRect`。

## 参数

`rect` 是页面在当前坐标中的矩形，`size` 是页面尺寸，`covered` 是覆盖进度。返回值向页面中心缩小，适合自定义卡片转场的绘制和命中区域计算。

```dart
final rect = prism.recededRect(pageRect, viewportSize, animation.value);
```
