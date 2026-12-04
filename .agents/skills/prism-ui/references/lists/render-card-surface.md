# RenderCardSurface

实现卡片表面的布局、绘制、命中测试和按钮语义。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/card_surface.dart#L147)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`RenderCardSurface`。

## 与组件的关系

由 [`CardSurface`](card-surface.md) 创建，布局时将视觉表面居中放入点击目标，绘制时监听 `transition`、`pressed` 和可选火花。配置布局参数会请求重新布局，更新颜色或动画会请求重绘。命中已有激活能力的后代时，表面会让出自己的指针按下处理。需要复用完整交互时从 [`CardSurface`](card-surface.md) 或 [`PressSurface`](../foundation/press-surface.md) 进入。
