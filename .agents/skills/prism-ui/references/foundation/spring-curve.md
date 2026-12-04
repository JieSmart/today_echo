# SpringCurve

将弹簧前段映射为最终严格落在一的动画曲线

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/motion.dart#L11)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`SpringCurve`。

## 参数与用法

构造器接收 `SpringDescription` 与必填 `seconds`。弹簧模拟运行前段，剩余误差线性补偿，因此时间 1 时精确到终点。seconds 应与控制器时长映射后的时间单位一致。
