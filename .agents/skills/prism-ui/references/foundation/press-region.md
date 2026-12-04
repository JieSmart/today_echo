# PressRegion

为任意子树添加点击、hover、焦点与键盘激活行为

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/press_region.dart#L7)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`PressRegion`。

## 参数与状态

`onTap` 非空时启用点击及 Activate 键，另可监听 `onHover`、`onPressedChanged`、`onFocusChange`。`shape`、`fill` 和 `overlay` 控制反馈绘制，`hoverColor` 只替换纯 hover 状态颜色。`canRequestFocus` 默认 true，`excludeFromSemantics` 与 `enableFeedback` 默认 false 和 true。`mouseCursor` 未设置时按是否可点击选择。

内置 `focusOverlay` 绘制键盘或遥控焦点，`hoverOverlay` 同时绘制 hover，`pressOverlay` 再包含按压状态。若组件自行表现状态，将 `overlay` 设为 null 并使用回调自行绘制。

```dart
prism.PressRegion(
  onTap: save,
  overlay: prism.PressRegion.hoverOverlay,
  shape: prism.AppShape.md,
  child: const SaveLabel(),
)
```
