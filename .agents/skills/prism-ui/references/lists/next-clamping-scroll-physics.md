# NextClampingScrollPhysics

提供不叠加惯性且在边界停止的夹紧滚动物理。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/scroll_behavior.dart#L101)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`NextClampingScrollPhysics`。

## 边界与惯性

继承 `ClampingScrollPhysics`，`carriedMomentum` 恒为零，连续甩动不会额外累加速度。越界时弹回边界，速度小于容差或朝已到达的边界运动时停止。可传 `parent` 参与物理链。

```dart
physics: const prism.NextClampingScrollPhysics()
```
