# seededColorScheme

从种子色与亮度生成完整的语义配色

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/color.dart#L27)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`seededColorScheme`。

## 参数与行为

`seedColor` 和 `brightness` 必填，`style` 缺省为 `ColorStyle.vivid`。生成值包含固定色阶、容器色、错误色及表面色角色，主色会按风格与亮度调整。用于常规应用主题时优先通过 `ColorScheme.fromSeed` 建立同一入口。

```dart
final scheme = prism.seededColorScheme(
  seedColor: const Color(0xff6750a4),
  brightness: Brightness.light,
);
```
