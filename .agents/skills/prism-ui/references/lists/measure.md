# Measure

按指定文本缩放因子缓存文本尺寸和常用排版高度。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/measure.dart#L9)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`Measure.of`。

## 构造与测量

用 `Measure.of(context, textScaleFactor)` 创建实例。`computeTextSize(Text, maxWidth: ...)` 使用本地化信息、文本样式、最大行数和文本方向测量，缓存最多 512 个键。每次测量都会释放内部 `TextPainter`。`textHeight` 及 `listTitleHeight`、`listSubtitleHeight`、`cardHeaderHeight`、`listRowHeight`、`listTwoLineRowHeight` 提供主题排版指标。

```dart
final measure = prism.Measure.of(context, 1.0);
final size = measure.computeTextSize(const Text('状态'));
```
