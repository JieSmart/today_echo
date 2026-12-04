# LineChart

将一段数值样本绘制为平滑曲线和低透明度面积图。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/line_chart.dart#L5)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`LineChart`。

## 数据约定

必传 `values`、`revision`、`capacity`、`minScale`、`color` 和 `baselineRatio`。`capacity` 必须大于 1，`minScale` 必须为正数。组件保留最近一段样本并用高斯核平滑，曲线采用受限 Catmull-Rom 斜率，避免峰值越过顶部或曲线低于零。

每追加一个样本就让 `revision` 增加一次。清空、重置或其他无法表示为追加的改变应传入新的修订关系，让组件从当前窗口重建序列。组件自身没有逐帧动画，适合高频采样的局部重绘。

```dart
prism.LineChart(
  values: samples,
  revision: sampleRevision,
  capacity: 60,
  minScale: 1,
  color: const Color(0xFF285DB0),
  baselineRatio: 0.9,
)
```
