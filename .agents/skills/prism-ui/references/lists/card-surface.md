# CardSurface

将形状、交互状态和点击目标合成一个低层单子组件表面。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/card_surface.dart#L22)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`CardSurface`。

## 渲染输入

传入 `shape`、`fill`、`side` 和对应用于插值的 `previousFill`、`previousSide`。`transition` 控制颜色和边框过渡，`pressed` 提供 `0` 到 `1` 的按压强度，`look` 与 `brightness` 确定按压样式。`hover`、`inkColor` 默认为透明，可另传 `sparkles`。

`padding` 与 `minimum` 约束绘制区域，`tapTarget` 可在父约束内扩展外围命中区。`childFills` 向子组件传递内部约束的下限，`clipsChild` 按表面形状裁剪子组件，二者默认关闭。`interactive` 和 `selected` 参与语义，`onTap` 供语义激活，`onPointerDown`、`onPointerEnd`、`onHover` 提供指针信号。常见卡片请参见 [`Card`](card.md) 和 [`PressSurface`](../foundation/press-surface.md)。
