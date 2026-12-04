# 实现前一致性核对（shadcn-restyle）

- 日期：2026-12-03
- 代码基线：`/Users/jiesmart/CodeProjects/today_echo/.worktrees/wt_shadcn`，HEAD `d7c7e71`
- 核对对象：`PRODUCT.md`、`UI.md`、`prototype/design-system.html`、`screens.txt`
- 方法：逐项对照代码与测试；`shadcn_ui 0.61.2` 源码在 `/tmp/shadcn_ui_0612`，`gpt_markdown 1.4.1` 用 pub 缓存；展示稿跑 `selfcheck.mjs`（14 section、无横向溢出、无蓝色残留）

## 结论

8 个必核项全部核对。发现并修正 **40 处**文档问题（按文件：UI.md 24、PRODUCT.md 8、design-system.html 8；screens.txt 无需改）。其中 6 处会直接影响实现，已全部在文档里定死：

1. `ui_prefs.json` 的键是 **`glass`**，不是 `glassMode`。
2. HUD 内容层圆角必须与原生 `NSVisualEffectView` 的 **16** 对齐，不能写 12。
3. HUD 实时字幕是 **滚动列表**（贴底跟随、上滚暂停），不是“两行”；状态行有 **pin 开关**，暂停时显示原因，停止时整窗隐藏。
4. 外观删除玻璃档位要连 `glassModeProvider` / `GlassMode` / `liquidGlass` 驱动一起删；旧 `glass` 键忽略，下次写入只留 `textScale`。
5. “处理中”用 **条纹/不确定进度条**，不是转圈；状态卡的录制点常亮，呼吸只在 HUD。
6. `gpt_markdown 1.4.1` 的 `GptMarkdownThemeData` 没有正文槽位，正文必须另经 `GptMarkdown(style:)` 传入。

**阻塞实现的分歧：无。** 剩余 4 条非阻塞记录见文末。

---

## 一、8 个必核项

| # | 检查项 | 结论 | 修了什么 |
|---|---|---|---|
| 1 | `ui_prefs.dart` 的 JSON 键 | **不一致，已修**。代码写入/读取的键是 `glass`（`apps/today_echo/lib/services/ui_prefs.dart:35` `'glass': glassMode.name`；`:41` `switch (json['glass'])`），默认 `standard`（`:24`）。UI.md D1、§7、§8.2 原写 `glassMode`。 | UI.md D1 改为 `glass`，补值域 `off`/`standard`/`ultra`、旧键忽略读取、下次写入只写 `textScale` 自然丢弃；D1 同时明确移除 `glassModeProvider` / `GlassMode` / `liquidGlass` 驱动（不是只隐藏设置行）。§7、§8.2 同步改 `glass`。PRODUCT §4.2 补“下次写入只保留 textScale，旧键自然丢弃”。 |
| 2 | HUD 270×270、原生玻璃、透明窗/置顶/拖动 | **代码一致；文档部分错误，已修**。270×270：`macos/Runner/MainFlutterWindow.swift:26-28`、`:144`；透明窗：`:109-123`；置顶：`:112`；原生 `NSVisualEffectView`（`.hudWindow`/`darkAqua`/16 圆角）：`:128-142`；全屏可见：`:143`；拖动走 `startDrag → performDrag`：`:170-175`；不开 `isMovableByWindowBackground`：`:145-151`；pin 改 `level`：`:176`。Dart 侧：`live_hud.dart:66-67`（纱 0.70 / 圆角）、`:171`（呼吸仅录制且未减少动效）、`:221-241`（四相位）、`:317`（计时仅录制）、`:339`（pin）、`:371-381`（暂停原因）、`:401`（滚动字幕）、`:451`（结束本段仅录制）、`:471`（恢复主窗）；停止时隐藏：`hud_window_transition.dart:19-27`。 | UI.md §4.10 重写：内容层圆角改 **16**（与原生玻璃一致）；补 pin（13px，28 命中区，开始监听回置顶）；字幕改 **滚动列表**（贴底跟随、上滚暂停、回底恢复）；补“暂停时优先显示原因”“停止时整窗隐藏”“状态覆盖监听/录音/暂停”。§2.3 把 HUD 从 `lg 12` 移到 `dock 16`。PRODUCT §4.2 的“原生圆角 16”保持；D3 与 §4.10 的“两行字幕”改成“多行滚动字幕”。prototype CSS `.hud` 圆角 12 → 16，HUD 结构补 pin 与滚动字幕说明。 |
| 3 | 桌面侧栏 4 destination + 左下设置；窄屏 dock 5；收缩 `max(48, windowControls.width)`，macOS 70；840 断点 | **一致，无需改**。桌面 4 项：`apps/today_echo/lib/ui/adaptive/adaptive_scaffold.dart:188-193`；设置按钮 `Key('sidebar-settings')`：`:411`；窄屏 5 项：`:277-283`；收缩宽：`:56-57`、`:208-212`；macOS `windowControls = Size(70, 28)`：`app_view_scope.dart:53`；840：`page_layout.dart:8`；角标：`adaptive_scaffold.dart:461`、`:519`。UI.md §4.9/§5.1 与 PRODUCT §4.3 数值一致。 | 无。CONSISTENCY 记录证据。 |
| 4 | 关键测试锚点 | **全部存在**。见下表。 | 无；文档已保留这些 Key 契约（PRODUCT §九、AUDIT M3 清单）。 |
| 5 | 状态语义矩阵与代码落点 | **部分覆盖，已修**。代码状态：`RecorderPhase.stopped/listening/recording/paused`（`packages/echo_core/lib/src/contracts/control.dart:8-20`）、`ProcessingStatus.recorded/denoised/completed/failed`（`models/recording.dart:11-23`）、`TriageStatus.processing/pending/confirmed/rejected`（`models/triage.dart:17-30`）。UI.md 矩阵缺 `stopped`；HUD 页状态缺“监听中”；状态卡录制点写成呼吸（代码常亮，呼吸只在 HUD）；“处理中”UI 写条纹而 PRODUCT 写转圈。 | UI.md §3.1 增加“已停止（未监听）”行；§3.2 增加“暂停竖条 / 停止方块”两条形状；§2.5/§3.1/§4.5 明确“状态卡常亮、HUD 呼吸”；§5.2 今天补“已停止”、HUD 补“监听中”。PRODUCT §4.1 增加“已暂停 / 已停止”两行，把“处理中”的“转圈”改为“忙动效（条纹/不确定进度条）”；P8 同步。prototype 状态矩阵补“已停止”行，录制中说明改为“实心点（HUD 呼吸）”。 |
| 6 | UI.md 引用的 shadcn_ui 组件名 | **一致，名称全部存在**。`ShadApp`/`ShadThemeData`/`ShadTextTheme`/`ShadColorScheme`（含 `custom`）/`ShadShadows`/`ShadButton`（6 变体）/`ShadInput`/`ShadSwitch`/`ShadSlider`（含 `divisions`）/`ShadToggleGroup`/`ShadCheckbox`/`ShadBadge`（4 变体）/`ShadDialog`（含 `.alert`）/`ShadTooltip` 均在 0.61.2；`ShadToaster` + `ShadSonner` 存在。UI.md 没有引用不存在的 `ShadAlertDialog`、`showShadToast`、`Sidebar`、`Dock`、`Spinner`；导航明确写“应用侧自组”，spinner 写自绘。 | 补显式名称：确认框写 `ShadDialog`、危险确认写 `ShadDialog.alert`、toast 写 `ShadSonner`。补一条实现事实：`ShadBadge.destructive` 库默认是实心红（`default_theme_variant.dart:200-204`），UI 要的 10% 淡底 + 35% 边框需用 `ShadBadge.raw` 或主题覆写。 |
| 7 | 设置 12 组、双入口共用、外观只剩文字大小 | **代码一致；文档补全，已修**。12 组：`settings_sections.dart:41-56`；5 个类目：`:69-87`；全屏页与弹窗共用 `settingsCategories` + `buildSettingsSection`：`settings_page.dart:170`、`settings_dialog.dart:137-148`、`:180`。弹窗 960×640：`settings_dialog.dart:28-30`；左列 176：`:113`；内容 key：`:178`；关闭 key：`:165`。当前外观组仍有两行（玻璃 + 文字大小，`settings_sections.dart:798-845`），这是 D1 的删除目标，不是文档错误；删除后只剩 `text-size`（`:828`）。UI.md 原写设置弹窗“中缝 32”、全页“两组分栏”，与代码不符（弹窗右栏内边距 24；全页窄屏单列、宽屏每类目两列）。 | UI.md §4.6 补“5 个类目标题下 12 组，两入口共用同一份清单”；弹窗规格改“左列 176；右栏内边距 24”；全页改“窄屏单列；宽屏每类目内两列（中缝 32），隐私通栏”。§5.1 弹窗尺寸同步。prototype 设置弹窗说明补“示例 5 组，实际 12 组”。 |
| 8 | `gpt_markdown ^1.4.1` 的 material_ui 事实与主题接线 | **基本一致；正文接线写错，已修**。1.4.1 依赖 `material_ui ^1.3.0`（`~/.pub-cache/hosted/pub.dev/gpt_markdown-1.4.1/pubspec.yaml:14`），要求 Flutter ≥3.44；本机 Flutter 3.50.1 / Dart 3.14，满足。`GptMarkdownThemeData` 字段只有 h1–h6、highlight、hr、link、inlineCode、styleSheet（`lib/theme.dart:24-40`），**没有正文槽位**；正文走 `GptMarkdown(style:)`（`lib/gpt_markdown.dart:124`、`:201`）。现有代码正是 `GptMarkdownTheme` + `GptMarkdown(style: bodyStyle)`（`summary_page.dart:891-893`）。UI.md §2.1 原写“GptMarkdownTheme 接标题/正文/代码…”，PRODUCT §九 原写“GptMarkdownTheme 把标题/正文…全部映射”，均不准确。 | UI.md §2.1 改为：`GptMarkdownTheme` 接标题/代码/链接/引用/表格/checkbox/alert，正文基准样式另经 `GptMarkdown(style:)` 传入。PRODUCT §九 同步。 |

### 组件名证据（shadcn_ui 0.61.2）

`/tmp/shadcn_ui_0612/lib/src/theme/data.dart:54`（ShadThemeData）、`lib/src/theme/text_theme/theme.dart:244`（ShadTextTheme.family）、`lib/src/theme/color_scheme/base.dart:40,124`（ShadColorScheme.custom）、`lib/src/theme/themes/shadows.dart:3`（ShadShadows）、`lib/src/components/button.dart:16`（6 变体）、`lib/src/components/badge.dart:9`（4 变体）、`lib/src/components/input.dart:46`、`lib/src/components/switch.dart:18`、`lib/src/components/slider.dart:55`、`lib/src/components/toggle_group.dart:40`、`lib/src/components/checkbox.dart:18`、`lib/src/components/tooltip.dart:20`、`lib/src/components/dialog.dart:89,200`（showShadDialog / ShadDialog.alert）、`lib/src/components/toast.dart:23`（ShadToaster）、`lib/src/components/sonner.dart:41`（ShadSonner）。`lib/src/components/` 下没有 sidebar/dock/spinner 组件，grep 也没有 `ShadAlertDialog` / `showShadToast`；UI.md 未使用这些名字。

### 关键测试锚点证据

| 锚点 | 定义位置 | 测试使用（例） |
|---|---|---|
| `toggle-listening` | `lib/ui/pages/today/recording_status_card.dart:154` | `test/recording_status_card_test.dart`、`test/today_page_test.dart` |
| `card-finish-segment` | `lib/ui/pages/today/recording_status_card.dart:194` | `test/recording_status_card_test.dart`、`test/text_scale_test.dart` |
| `hud-finish-segment` | `lib/ui/hud/live_hud.dart:451` | `test/hud/live_hud_test.dart:361` |
| `hud-restore` | `lib/ui/hud/live_hud.dart:471` | `test/hud/live_hud_test.dart:285` |
| `hud-pin-toggle` | `lib/ui/hud/live_hud.dart:339` | `test/hud/live_hud_test.dart:418-424` |
| `sidebar-settings` | `lib/ui/adaptive/adaptive_scaffold.dart:411` | `test/adaptive_test.dart`、`test/app_shell_test.dart` |
| `settings-dialog-content` | `lib/ui/pages/settings/settings_dialog.dart:178` | `test/app_shell_test.dart:149` |
| `settings-dialog-close` | `lib/ui/pages/settings/settings_dialog.dart:165` | `test/app_shell_test.dart:159` |
| `confirm-clip` | `lib/ui/pages/sort/sort_page.dart:324`、`lib/ui/pages/today/clip_card.dart:419` | `test/sort_page_test.dart`、`test/clip_card_retranscribe_test.dart` |
| `reject-clip` | `lib/ui/pages/sort/sort_page.dart:333`、`lib/ui/pages/today/clip_card.dart:434` | `test/sort_page_test.dart` |
| `unconfirm-clip` | `lib/ui/pages/today/clip_card.dart:463` | `test/sort_page_test.dart` |
| `retranscribe-clip` | `lib/ui/pages/today/clip_card.dart:478` | `test/clip_card_retranscribe_test.dart` |
| `recover-clip` | `lib/ui/pages/sort/sort_page.dart:502` | `test/sort_page_test.dart` |
| `purge-clip` | `lib/ui/pages/sort/sort_page.dart:508` | `test/sort_page_test.dart` |
| `search-field` | `lib/ui/pages/search/search_page.dart:88` | `test/search_page_test.dart` |
| `search-include-trashed` | `lib/ui/pages/search/search_page.dart:158` | `test/search_page_test.dart` |
| `summary-today` | `lib/ui/pages/today/today_page.dart:303` | `test/today_page_test.dart`、`test/router_test.dart` |
| `generate-now` | `lib/ui/pages/summary/summary_page.dart:674` | `test/summary_page_test.dart` |
| `generate-weekly` | `lib/ui/pages/summary/summary_page.dart:338` | `test/summary_page_test.dart` |
| `side-nav-badge-*` | `lib/ui/adaptive/adaptive_scaffold.dart:461` | `test/adaptive_test.dart:211-230` |
| `dock-badge-*` | `lib/ui/adaptive/adaptive_scaffold.dart:519` | `test/adaptive_test.dart:238-252` |

## 二、状态覆盖矩阵（代码落点 × 文档）

| 状态 | 代码落点 | UI.md 覆盖 | 结论 |
|---|---|---|---|
| 录音中 | 今天页头胶囊 `today_page.dart:387-399`；状态卡 `recording_status_card.dart:88-92`；LiveClip `today_page.dart:675+`；HUD `live_hud.dart:221-241` | §3.1、§3.2、§4.5、§4.10、§5.2 | 覆盖；补“状态卡常亮、HUD 呼吸” |
| 监听中 | 今天页头/状态卡；HUD 状态行 | §3.1、§4.10、§5.2 | 覆盖；HUD 页状态表补“监听中” |
| 已暂停 | 状态卡 `recording_status_card.dart:206`（原因）；今天页横幅 `today_page.dart:461-488`；HUD `live_hud.dart:371-381` | §3.1、§3.2、§4.10、§5.2 | 覆盖；HUD 补“暂停时优先显示原因” |
| 已停止 | 状态卡 `recording_status_card.dart:88-92`；HUD 隐藏（`hud_window_transition.dart:19-27`） | 原缺，已补 §3.1/§3.2/§5.2 | 已补齐；HUD 不显示“已停止” |
| 处理中 | 片段卡 `clip_card.dart:219-221`、`:301-321`；归置行 `sort_page.dart:235-237` | §3.1、§3.2、§4.7、P8 | 覆盖；动效统一为条纹/不确定进度条 |
| 待确认 | 今天筛选 `today_page.dart:584-589`；归置 `sort_page.dart:79-80`；总结 `summary_page.dart:523-539` | §3.1、§3.2、§4.5、§5.2 | 覆盖 |
| 已确认 | 今天筛选；片段卡 `clip_card.dart:455-492`；总结只收 confirmed | §3.1、§3.2、§4.5、§5.2 | 覆盖 |
| 最近删除 | 今天筛选；归置 `sort_page.dart:365-520`；搜索开关 `search_page.dart:158` | §3.1、§3.2、§4.7、§5.2 | 覆盖；搜索命中卡不带状态徽章（见文末） |
| 失败 | 片段卡 `clip_card.dart:266-295`；总结错误 `summary_page.dart:301-308`、`:486-494` | §3.1、§3.2、§4.7、P8 | 覆盖 |

引导页、模型页不承载片段状态；按“不适用”处理。HUD 在 `stopped` 时整窗隐藏，因此只有监听/录音/暂停三态。

## 三、文档改动清单

### UI.md（24 处）

1. D1：`glassMode` → `glass`；补值域、忽略读取、下次写入丢弃；明确移除 `glassModeProvider`/`GlassMode`/`liquidGlass` 驱动。
2. D3：`两行字幕` → `多行滚动字幕`。
3. §2.1：`GptMarkdownTheme` 接标题/代码/链接/引用/表格/checkbox/alert；正文经 `GptMarkdown(style:)`。
4. §2.3：HUD 内容块圆角从 `lg 12` 移到 `dock 16`。
5. §2.5：实心点改为“HUD 呼吸、状态卡常亮”。
6. §3.1 录制中：形状线索同步“HUD 呼吸，状态卡常亮”。
7. §3.1：新增“已停止（未监听）”行。
8. §3.2：新增“暂停竖条”“停止方块”形状。
9. §4.2：搜索占位改为现有 l10n「搜索文字稿…」。
10. §4.4：补 `ShadBadge.destructive` 需 raw/主题覆写为 10% 淡底。
11. §4.5：状态卡录制点改“常亮（呼吸只在 HUD）”。
12. §4.6：设置弹窗补 12 组/双入口。
13. §4.6：设置全页改“窄屏单列；宽屏每类目内两列”。
14. §4.6：确认框写 `ShadDialog`、危险确认写 `ShadDialog.alert`。
15. §4.6：toast 写 `ShadSonner`。
16. §4.8：补“布局规范、文案与出口沿用现有 l10n/交互”的说明。
17. §4.10：HUD 圆角 16；补 pin、滚动字幕、暂停原因、停止隐藏、状态覆盖；BACKLOG 改“多行滚动字幕”。
18. §5.1：设置弹窗改“左列 176；右栏内边距 24”。
19. §5.2：今天补“已停止”。
20. §5.2：HUD 补“监听中”，注明停止隐藏。
21. §7：旧 `glassMode` 键 → `glass`。
22. §8.2：`docs/PRODUCT.md` 明确路径；键改 `glass`、下次写入丢弃。
23. §9：文字大小未验证项注明“主窗；HUD 固定 1.0”。
24. §9：截图说明改为当前脚本的 5 张整页；注明 28 张旧分节截图不作为本轮证据。

### PRODUCT.md（8 处）

1. P7：HUD 验收改为“文字固定 1.0，不随应用级/系统文字大小放大，270×270 内不溢出”。
2. §4.1：新增“已暂停”“已停止”两行。
3. §4.1：“处理中”由“转圈”改为“忙动效（三根条纹或不确定进度条）”。
4. P8：“处理中（中性、转圈）”改为“中性忙动效（条纹/不确定进度条）”。
5. §4.2：旧 `glass` 字段补“下次写入只保留 textScale，自然丢弃”。
6. §4.4：HUD 文字“不接应用级、也不随系统 textScaler 放大，按 1.0 验收”。
7. §九：gpt_markdown 正文经 `GptMarkdown(style:)`，主题接标题/代码/链接/引用/checkbox/table/alert。
8. §九：HUD 独立 engine 固定 1.0，不接应用级与系统 textScaler；270×270 按 1.0 验收。

### prototype/design-system.html（8 处）

1. `.hud` 圆角 12 → 16（与原生玻璃一致）。
2. 搜索占位「搜索说过的话」→「搜索文字稿…」。
3. 状态矩阵新增“已停止”行（outline + stop 方块）。
4. 录制中说明改为“实心点（HUD 呼吸），等宽计时”。
5. HUD 结构补 pin 图标（13px、旋转 45°）。
6. HUD 结构说明改为“滚动实时字幕”，补暂停原因与“停止隐藏”。
7. HUD 边界说明补“圆角 16”“不接系统 textScaler”“停止整窗隐藏”。
8. 设置弹窗说明补“示例 5 组，实际 12 组，两入口共用清单”。

### screens.txt

未改。14 个 section id（position/tokens/type/states/buttons/forms/badges/cards/overlays/progress/empty/layout/hud/rules）与 `design-system.html` 的 `<section data-screen>` 一一对应；它描述的是展示稿 section，不是应用页面。UI.md §5.2 的应用页面清单另列，二者不是同一层清单。

## 四、未改但记录（非阻塞）

1. **空态示例文案与现有 l10n 不完全一致**：现有今天空态只有「这一天还没有录音」（`apps/today_echo/lib/l10n/app_zh.arb:55`），搜索空态只有「没有找到相关内容」（`:91`），没有 UI.md 示例里的副文案/按钮。UI.md §4.8 已加说明：示例只示意布局，落地沿用现有 l10n 与现有出口，不新增按钮。实现时按此执行。
2. **搜索结果不标记最近删除**：打开「包含最近删除」后，命中卡（`search_page.dart:446+`）不显示片段的三分类徽章，最近删除片段在搜索结果里与普通片段外观相同。文档没有承诺标记；本轮不扩范围，建议进 BACKLOG（P3，找回过内容时可能误判）。
3. **28 张旧分节截图未重拍**：当前 `selfcheck.mjs:103-107` 只拍 5 张整页；`walkthrough/design-system/` 里其余 28 张是旧版脚本产物，不能作为本轮证据。UI.md §9 已如实写明。
4. **设置弹窗关闭按钮形态**：代码是 `TextButton.icon`（X + 「取消」，`settings_dialog.dart:164-169`），UI.md 写“底部关闭文字按钮”。属视觉细节，不阻塞；实现可按 UI.md 做纯文字，或保留图标但统一文案。

## 五、实现时必须守住的点

- 原生侧不动：`MainFlutterWindow.swift` 的 270×270、透明三清、`NSVisualEffectView`、`floating`、`canJoinAllSpaces/fullScreenAuxiliary`、`performDrag`、`setAlwaysOnTop` 全部保留；只换 Dart 内容。
- HUD 根必须透明（不铺不透明页面背景），内容层圆角 16，玻璃与内容层四角对齐。
- HUD 字幕保留滚动与贴底跟随，不能回退成固定两行；pin、暂停原因、结束本段（仅录音中）、打开主窗口四个交互都在。
- 删除玻璃档位时连驱动一起删，不要只删设置行；旧 `glass` 键忽略，不阻断启动。
- `gpt_markdown` 正文必须同时给 `GptMarkdown(style:)`，只包 `GptMarkdownTheme` 会落回 Material 回落正文/颜色。
- 处理中统一用条纹/不确定进度条，不再出现转圈；状态卡录制点常亮，呼吸只在 HUD。
