# Surface

在形状内承载子内容、默认文字样式与可选阴影

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/surface.dart#L194)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`Surface`、`Surface.transparent`。

## 参数与变体

常规构造器可设置 `color`、`shape`、`clipBehavior`、`elevation`、`shadowColor`、`textStyle` 与必填 `child`。默认颜色透明但仍吸收命中。`Surface.transparent` 仅绘制形状边线且让命中穿透，不绘制填充或阴影。

裁剪只有在提供 shape 时才按该轮廓执行。透明变体要剪裁子内容时需设置非 `Clip.none` 的 `clipBehavior`。

```dart
prism.Surface(
  color: context.colorScheme.surface,
  shape: prism.AppShape.md,
  elevation: 2,
  child: const Content(),
)
```
