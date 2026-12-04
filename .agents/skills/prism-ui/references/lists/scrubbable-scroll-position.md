# ScrubbableScrollPosition

为滚动位置添加是否正在滚动条精细拖动的状态位。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/scroll_behavior.dart#L188)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 混入

将 mixin 与自定义 `ScrollPosition` 一起使用。滚动条开始拖拽时把 `isScrubbing` 设为 `true`，松手或取消时恢复 `false`。默认值为 `false`。

```dart
class AppPosition extends ScrollPosition with prism.ScrubbableScrollPosition {
  AppPosition({required super.physics, required super.context});
}
```
