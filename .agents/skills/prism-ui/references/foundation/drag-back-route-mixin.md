# DragBackRouteMixin

为 ModalRoute 提供跟手回退、速度判定与弹簧归位

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/drag_back.dart#L43)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 混入要求

混入自定义 `ModalRoute<T>` 子类，在 route 转场构建中用 `dragBackDetector(child)` 包住页面，并通过 `dragBackSlide(context, animation, child)` 保持滑动容器始终位于同一树位置。`isDragBackActive` 表示跟手期间及释放归位期间的交互状态。

## 行为与覆盖点

横向滚动区、滑块与文本框可在手势竞技场中优先取得手势。`dragBackPops` 默认按位移加 0.35 秒速度预测是否超过页面宽度阈值，子类可覆写受保护的 axis、downward、slop、spring、target 与回调钩子。释放后会等待归位或 pop 完成，并尽量恢复手势前的焦点。`dragBackDownward` 默认 false。

```dart
class DetailRoute<T> extends PageRoute<T> with prism.DragBackRouteMixin<T> {
  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation, Widget child) {
    final detected = dragBackDetector(child);
    return dragBackSlide(context, animation, detected);
  }
}
```
