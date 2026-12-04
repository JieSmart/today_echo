# LiquidGlassScope

为子树启用玻璃控件并设置全局质量层级

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/liquid_glass.dart#L60)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`LiquidGlassScope`、`LiquidGlassScope.of`、`LiquidGlassScope.qualityOf`。

## 参数与读取

必填 `enabled` 与 `child`，`quality` 默认 ultra。`of(context)` 无 scope 时返回 false，`qualityOf(context)` 默认 ultra。是否可采集背景还需要放在 [`LiquidGlassHost`](liquid-glass-host.md) 中。

```dart
prism.LiquidGlassScope(
  enabled: true,
  quality: prism.LiquidGlassQuality.standard,
  child: content,
)
```
