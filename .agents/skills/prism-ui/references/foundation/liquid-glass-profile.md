# liquidGlassProfile

计算路径沿中心辐射方向的轮廓采样数据

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/liquid_glass.dart#L1632)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`liquidGlassProfile`。

## 参数与约束

接收 `Path outline` 与局部 `center`，返回给 shader 使用的采样距离。中心到边界须满足单次交点约束。主要用于自定义玻璃 pane，不用于普通图形绘制。
