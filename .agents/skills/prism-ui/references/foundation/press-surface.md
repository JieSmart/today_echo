# PressSurface

组合填充、按压墨水、焦点环、文本样式与命中区域

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/press_surface.dart#L16)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`PressSurface`。

## 参数与行为

必填 `fill`、`shape` 与 `child`。`look` 默认 ink，可选 tint 或 none。`side`、`ringColor`、`ringStandsOff` 控制描边与焦点环，`foreground`、`inkColor`、`iconSize`、`textStyle` 设置内容样式，`padding`、`minimum`、`tapTarget` 控制视觉尺寸和命中尺寸。

`onPressed` 为空或 `inert` 为 true 时不可交互。`selected` 和 `statesController` 暴露选择与 widget states，`reportsHover` 决定是否向 controller 报告 hover，`showsHover` 控制是否绘制悬停态。`childFills` 让子级填满表面，`clipsChild` 将子级裁在形状内。嵌套交互子级可赢得点击，表面不会重复认领其按压。

```dart
prism.PressSurface(
  fill: context.colorScheme.primary,
  shape: prism.AppShape.md,
  foreground: context.colorScheme.onPrimary,
  onPressed: save,
  child: const Text('保存'),
)
```
