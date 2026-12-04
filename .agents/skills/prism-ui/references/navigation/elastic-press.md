# ElasticPress

为控件提供按压膨胀、拖动拉伸、释放回弹和悬停反馈。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/navigation_dock.dart#L425)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`ElasticPress`、`ElasticPress.maybeOf`、`ElasticPress.growthOf`、`ElasticPress.paintBoundsOf`、`ElasticPress.followPresses`、`ElasticPress.liftOf`。

## 参数与行为

`enabled` 控制效果，`pullPastEdges` 允许拖过边缘，`maxGrowth` 与 `maxPull` 限定膨胀和拉动，`panelOf` 指定大布局盒内实际受压的面板矩形。孩子的布局和命中区域保持原位，变化只作用于绘制。`maybeOf(context)` 可查找祖先 handle。`growthOf(side)` 计算给定长边的按压缩放，`paintBoundsOf(box)` 得到绘制范围，`followPresses` 订阅按压位移并返回取消回调，`liftOf(box)` 读取最近按压抬升量。

```dart
prism.ElasticPress(child: const MyControl())
```
