# ColorScheme

保存组件使用的明暗、内容、轮廓与表面颜色角色

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/color_scheme.dart#L7)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`ColorScheme.fromSeed`、`ColorScheme.of`、`ColorScheme`、`ColorScheme.light`、`ColorScheme.dark`、`ColorScheme.lerp`。

## 创建与读取

`fromSeed` 接受种子色、可选 `Brightness`（默认浅色）和默认 `soft` 的 [`ColorStyle`](color-style.md)。构造器允许直接指定角色，`light` 与 `dark` 具备便捷默认值。扩展角色如容器、fixed、表面容器、轮廓、scrim 和 inverse 色未显式指定时会回退到相邻基础角色，因此手工组装时宜优先用 `fromSeed` 或完整传入需要的角色。

`of(context)` 读取最近 [`Theme`](theme.md) 中的方案。`copyWith` 按提供字段复制，`lerp(a, b, t)` 在两方案间插值，brightness 在 `t == 0.5` 处分界。

```dart
final scheme = prism.ColorScheme.fromSeed(
  seedColor: const Color(0xff6750a4),
  brightness: Brightness.light,
);
final adapted = scheme.copyWith(surface: const Color(0xfffafafa));
```
