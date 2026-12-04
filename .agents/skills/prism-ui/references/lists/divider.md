# Divider

在指定的纵向占位中绘制居中的水平分隔线。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/divider.dart#L5)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`Divider`、`Divider.colorOf`、`Divider.createBorderSide`。

## 尺寸与样式

`height` 默认 `16`，控制整条分隔线的占位。`thickness` 默认 `0`，由 Flutter 边框绘制为细线。`colorOf(context)` 取主题 `onSurface` 的 14% 透明度，`createBorderSide(context)` 生成同色零宽度边框。

```dart
const prism.Divider(height: 12)
```
