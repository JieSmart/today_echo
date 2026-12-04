# ColorExtension

提供颜色透明度、HCT 色调和十六进制便捷访问

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/color.dart#L242)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 用法

`opacity80`、`opacity60`、`opacity50`、`opacity38`、`opacity30`、`opacity12`、`opacity15`、`opacity10` 与 `opacity0` 返回对应 alpha 的新颜色。`tone` 读取 HCT 色调，`shiftTone(delta)` 在 0 到 100 内平移色调并保留色相和色度，`hex` 返回不含 alpha 的大写 `#RRGGBB`。

```dart
final border = scheme.outline.opacity50;
final lighter = scheme.surface.shiftTone(4);
final cssHex = lighter.hex;
```
