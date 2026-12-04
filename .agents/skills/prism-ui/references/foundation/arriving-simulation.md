# ArrivingSimulation

在弹簧越过目标时提前结束模拟并落在目标值

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/motion.dart#L33)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`ArrivingSimulation`。

## 参数与用法

传入底层 `Simulation` 与必填 `end`。`x`、`dx` 委托给原模拟，`isDone` 在模拟完成或从起点越过终点时为 true，适合控制器不应停留在过冲值的场景。
