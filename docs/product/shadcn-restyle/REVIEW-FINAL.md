# 批 0 复审（修复 + 清尾）

- 结论：**可交付**（无 P0/P1）
- 证据：`dart analyze` exit 0（4 条既有 info）；`dart format` 472 files 0 changed；`flutter test` 667 例全绿；echo_core 273 / echo_summary 168 绿；lib/test/integration_test 的 prism/AppUiLocalizations/LiquidGlass/GlassMode 零命中；pubspec/lock 无 prism_ui；shadcn_ui 0.61.2 / material_ui 1.12.0 / gpt_markdown 1.4.1。

## 上一轮 P1/P2 闭环

1. tooltip：EchoTooltip 显式 caption1 + primaryForeground，13 处消费全接入，对比度测试 ≥4.5。
2. 开关：EchoSwitch 未选态 1px input 描边 + Semantics，设置/搜索接入，测试覆盖。
3. 分段阴影：主题 shadows 移除，per-item 选中 sm/未选空，测试覆盖。
4. 状态胶囊：minHeight 24 + 垂直留白，1.6 几何测试通过。
5. 三根壳 color：EchoTokens.systemUiColor，中性，HUD 测试断言。
6. 分段：视觉 32/轨道 38，外层 44 命中 + itemKeyBuilder，filter-* 恢复。

## 清尾

prism_ui/桥/legacy/AppUiLocalizations 全删；themeMode 统一 material_ui；l10n 生成物仅删 glassMode keys；DefaultTextStyle 顺序与 TECH 一致；更新提示 onTap 行为保留。

## 剩余 P3（走查/收尾处理）

- SettingsSegmented 命中仍 32，未补 44 命中带。
- EchoSegmented `_select` 未守卫 onChanged==null（当前消费点都传）。
- 更新提示生产 wiring 缺串联测试（组件级有）。
- echo_widgets chip 1.6 用例实际用 2.0 且未包 EchoTextScale。
- integration_test 的 moon 变体用例已失效，应删/改名。
- EchoSwitch semanticLabel 建议 required。
- 状态胶囊注释仍写 24–26。
- ThemeMode.system 下根壳系统色不随系统明暗刷新（中性色，不跟当前主题）。
- TECH §1.2/§1.3/§4.1/§6.3 仍写桥/legacy，docs-sync 回写。
