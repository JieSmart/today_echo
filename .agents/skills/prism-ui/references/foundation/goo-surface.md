# GooSurface

将相邻按压按钮绘制为互相流动的融合胶囊表面

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/goo.dart#L22)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`GooSurface`、`GooSurface.of`、`GooSurface.buttonBackground`。

## 参数与用法

`color` 与 `child` 必填，可提供 `glass` 样式与仅绘制在表面外侧的 `shadows`。在子树的按钮背景 builder 中返回 `GooSurface.buttonBackground(context, states, child)`，内容由 [`GooPane`](goo-pane.md) 关联到最近 GooSurface。`of(context)` 判断当前是否处于表面内。

```dart
prism.GooSurface(
  color: context.colorScheme.surfaceContainer,
  child: buttonRow,
)
```
