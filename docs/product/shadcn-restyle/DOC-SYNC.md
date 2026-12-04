# DOC-SYNC — shadcn 中性回写（2026-12-03）

- 文档基线：代码事实取 `.worktrees/wt_shadcn`（HEAD 未提交，`prism_ui` 已删，全量 shadcn_ui）；设计源取本轮 `UI.md` / `PRODUCT.md` / `CONSISTENCY.md` / `REVIEW-FINAL.md`。
- 范围：只改文档；不 commit、不 push、不改代码。

## 改了哪些文件

| 文件 | 改动 |
|---|---|
| `docs/DESIGN.md` | 整份重写为 shadcn 中性版（标题「Design — 今日回响（shadcn 中性）」）：理念、EchoTokens/ShadColorScheme 精确值、字体十三档、版式 840/220/70/4+设置/5 dock/720/680/760/1120、组件语言、无蓝状态矩阵、HUD 原生玻璃、Markdown、图标、无障碍、反例、日期+结论裁决台账。 |
| `AGENTS.md` | 基调与红线换为 shadcn 中性；Material 规则改为「页面组件不引回、material_ui 仅 3 根壳 ThemeMode」；踩坑删 Prism shader/按钮断言/pumpPage=PrismApp/ListRow·PopupValueText，换为 ShadPopover/ShadSlider/ShadInput/ShadSelect/EchoSegmented/gpt_markdown 正文 style；保留 worktree/提交/测试/840/HUD 多窗口等有效约定。 |
| `docs/CONTRIBUTING.md` | 删 Prism/玻璃/shader 残留；`ui_prefs` 只留 textScale（旧 `glass` 键忽略）；测试命令与 `pumpPage`=ShadApp；HUD 270×270 + 原生 NSVisualEffectView + 透明窗；gpt_markdown 1.4.1 经 `EchoMarkdown`；图标生成脚本；UI 依赖清单（shadcn_ui/material_ui/gpt_markdown/lucide）；保留托盘/launcher/多窗口有效备注。 |
| `docs/PRODUCT.md` | 外观设置删玻璃档位（只文字大小）；HUD 视觉=原生毛玻璃+shadcn 内容、固定 1.0；Flutter 版本理由改为 shadcn_ui 0.61.2 要求 ≥3.47（本机 3.50.1）；视觉语言作废口径改为以 shadcn 中性规范为准；产品行为主线未动。 |
| `docs/product/shadcn-restyle/TECH.md` | §1.1 删过渡 Prism 桥行；§1.2/§1.3 去 EchoPrismBridge；§1.4 prism 限制改为清尾后事实；§4.1 删 `echo_prism_bridge.dart`；§4.2 旧文件表改「已删除/清尾后事实」；§6.3 机械检查改为 3 根壳 ThemeMode、`EchoMarkdown` 落点。 |
| `docs/product/shadcn-restyle/UI.md` | 新增 §11 落地修订（2026-12-03）：今天页保留可展开 ClipCard 流；录音状态卡 8px 点 / 底部左侧方形开关+提示 / 右侧结束本段；其余与实现一致。§10 图标项改「已落地」。 |

## 关键替换

- 视觉体系：Prism 液态玻璃 / 蓝 seed / 青瓷 / 青灰 / 说话人五色 → shadcn zinc 中性、无蓝、唯一彩色 destructive 红、说话人五级中性灰、状态靠形状/层级/文字。
- 主题 token：`EchoColors` / `EchoPrismTheme` → `EchoTokens`（`ShadColorScheme` + `custom`）/ `EchoShadTheme` / `EchoTextStyle` / `EchoFonts` / `EchoTextScale`。
- 玻璃：设置三档与 `glassModeProvider`/`GlassMode`/`liquidGlass` 驱动删除；主窗无玻璃；HUD 唯一玻璃 = 原生 `NSVisualEffectView` + 透明窗，内容层 74% `background` + `inkBorder` 1px + 圆角 16。
- 测试壳：`pumpPage` 从 PrismApp 换 `ShadApp` + `EchoTextScale` + `AppViewScope`，`themeMode` 取 `material_ui.ThemeMode`。
- Markdown：`GptMarkdownTheme` 接线 + `GptMarkdown(style:)` 正文；1.4.1 无正文槽位。
- 图标：蓝声纹 → 墨块 `#1C1B18` + 纸白声纹 `#F1EEE8`（`tool/gen_icons.py`）。

## 残留检查

命令：`grep -rn "Prism\|prism_ui\|液态玻璃\|玻璃档位\|青瓷\|蓝色 seed" docs AGENTS.md`

- `AGENTS.md`、`docs/PRODUCT.md`、`docs/CONTRIBUTING.md`：零命中。
- `docs/DESIGN.md`：仅 §9.2 裁决记录的历史条目（青瓷/Prism/玻璃档位，均标「已被 2026-12-03 取代」）。
- 轮目录 `docs/product/shadcn-restyle/`：计划/审计/调研/状态/验收文件仍含 Prism 对照与清尾过程记录；`UI.md` 的 D1/§7/§8 是对照表与回写清单，属轮次记录。
- `docs/product/prism-ui-migration/`：上一轮迁移记录，整体保留。
- 两份日期记录仍提旧界面（历史记录，未改）：`docs/ui-click-test-2026-12-02.md`、`docs/native-crash-mic.md`。

## 实现与规范不一致处（已在文档按代码落）

- 滑块实际用库默认轨道 8 / 拇指 20（UI.md 写 4 / 16），DESIGN 按代码写。
- 日历面板没有「确认日 secondary 底」的实装，DESIGN 不写该状态；UI.md 落地修订只回写今天页与录音状态卡。
- 卡片操作行并非固定「最多三个动作」，DESIGN 改为按状态给动作按钮。
- 设置行说明实际 12.5（DESIGN 已按 12.5）。
- 截图/真机未复跑：本次仅文档回写，未改代码、未跑测试。

## 未做

- 未 commit / push。
- 未改 `docs/product/shadcn-restyle/CONSISTENCY.md`、`AUDIT.md`、`REVIEW-*.md`、`STATE.md` 等轮次评审记录。
- 未改代码、未重新生成图标。
