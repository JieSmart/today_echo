# 批 0 独立审查（loop-reviewer）

- 基线：worktree `wt_shadcn`（restyle/shadcn-ui）
- 范围：主题层、Echo 共享组件、根壳/导航/HUD 根/测试壳
- 结论：**需修复后复审**（无 P0）

## P1（必须修）

1. **tooltip 文字不可读**：`echo_shad_theme.dart:89-95` 只设 `primary` 底，`ShadTooltip` 内部固定用 `popoverForeground` 作正文色 → 亮色 `#09090B` 压 `#18181B`、暗色 `#FAFAFA` 压 `#FAFAFA`。消费点：`sort_page.dart:293`、`settings_widgets.dart:360`、`segment_detail_page.dart:356/537`。修法：新增 `EchoTooltip`（显式 `EchoTextStyle.caption1` + `scheme.primaryForeground`），替换页面直用；补对比度测试。
2. **开关未选态无边界**：`switchTheme` 未设描边，库默认边框 0；亮色轨道对白底约 1.09:1、暗色约 1.36:1，均低于 3:1。`EchoSwitch` 不存在，`settings_sections.dart:172`、`search_page.dart:170` 直接用裸 `ShadSwitch`。修法：新增 `EchoSwitch`（未选态 1px `scheme.input` 描边 + `Semantics(toggled:)`），两处消费接入；补边界测试。

## P2（本轮应修）

3. 分段选中/未选阴影相同（`primaryToggleTheme.shadows` 覆盖了 per-item decoration）：去掉主题 shadows，保留 EchoSegmented 的 per-item 选中 `sm`/未选空。
4. 状态胶囊固定 `height:24`，1.6 字高 25.6 会裁切：改 `minHeight:24` + 垂直留白，`_OutlineBadge` 同步；补 1.6 几何测试。
5. `ShadApp` 未传 `color`，默认 `Colors.blue` 进 Android 任务切换器/系统色：三处根壳（app/run_app/hud）显式传中性色。
6. 分段项高 36 与 UI.md 32–34 不符、命中 <44：视觉 32–36 但外层命中补到 ≥44；补逐项 Key 能力（批 A 的 filter-* Key 已丢）。

## P3（可修/记 BACKLOG）

- `speakerPaletteColor` 已无消费点且只返回亮色，删除或强制 context/brightness。
- `EchoPressable` 焦点环内缩 2px、无 offset；可点/不可点行标题横向差 2px。
- 侧栏 destination 行高 32 vs 设置入口 36，统一 36。
- builder 顺序与 TECH 描述不一致，桥内 body 注入被覆盖成死代码；二选一并改注释。
- 品牌图标/EmptyState/ListRow 语义重复；导航 tooltip 键盘聚焦不显示。
- `EchoDialog.input` 退场动画期间 dispose controller；`progress` 用 canPop 可能 pop 错路由。
- 测试缺口：tooltip 对比度、switch 未选描边、segmented 外部值同步、popup 选中/禁用、dialog 取消/遮罩、chip 1.6 几何、StatusBadge 四态、LiveWaveform。

## 已核对通过

导航 840/4+设置/5/220/70/250ms/角标/IndexedStack/Keys；HUD 透明根与 opaque:false；textScale 0.85–1.6 与 HUD 固定 1.0；无蓝/无青瓷/无裸色/selection 非蓝；依赖版本与 Shad 构造断言。
