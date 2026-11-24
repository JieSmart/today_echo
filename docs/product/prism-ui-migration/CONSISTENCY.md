# 一致性核对记录 — prism-ui-migration 轮（阶段 6 第 1 轮，迁移后）

> 时间：2026-11-24。核对对象：轮目录 PRODUCT.md（14 环主线、零配置兜底、拍板 4 项、异常表 E1-E11+M1-M12）、UI.md、TECH.md、WALKTHROUGH.md（第 1 轮走查）与 worktree `.worktrees/wt_prism_ui` 代码（以 worktree 为准）。
> 验证环境：Flutter 3.50.0-arm64（vfox 缓存路径 `.vfox/cache/flutter/v-3.50.0-arm64/`）。实测证据：`flutter test`（apps/today_echo）**483 全绿**、echo_core `dart test` 189 全绿、echo_summary 164 全绿；`dart analyze` 仅 2 条既有生成物 info（GlobalMaterial/CupertinoLocalizations 弃用提示，gen-l10n 模板不可手改）。
> 前提事实：环 3–14 代码全部在 worktree 工作区（79 文件未提交，仅环 2 有提交 80f5d69），以工作区代码为准核对。

## 一、主线 14 环验收逐条核对

| 环 | 验收标准（PRODUCT） | 代码/测试证据（worktree） | 结论 |
|---|---|---|---|
| 1. 升基线 | 3.47.9→3.50.0（vfox）；analyze 零新增、九包测试全绿、macOS 冒烟、界面无差异 | vfox 装有 3.50.0-arm64；**3.50.0 下 483 用例实测全绿**（3.47.9 下全部 loading 编译失败——缺 `ScrollCacheExtent`，TECH §1.2 记录属实）；WALKTHROUGH「冷启动→今天页空态」通过 | 一致（工具链版本要求此前无仓库内落点，已补 CONTRIBUTING，见问题 P2-3） |
| 2. 引依赖 | git 引入 prism_ui 锁 `ref: 6c47901`；`pub get` 成功；界面无变化 | `apps/today_echo/pubspec.yaml:48-51`（完整 commit 全串 `6c47901cc80b5325bdb9650579ca2e000a60b39e`）；`pubspec.lock:958-966` resolved-ref 一致；版本 0.1.2（未升 7831ade3，M9） | 一致 |
| 3. 换根 | ①5 Tab 可切换 ②录音→总结→搜索冒烟 ③明暗切换生效 ④textScaler 2.0 壳不溢出 ⑤全仓无 go_router | ①`app_shell_test`/`router_test`（IndexedStack + currentTabIndexProvider）②WALKTHROUGH 总结入口/搜索通过（录音待手点）③`app.dart:88-91`（theme/darkTheme）+ PrismApp ThemeCrossFade ④`adaptive_test` ⑤grep go_router **0 处**、`router.dart` 已删（git D） | 一致（②中录音段待手点，WALKTHROUGH 已标） |
| 4. 建样张 | ①全形态可见 ②textScaler 2.0/明暗/玻璃三档 ③后续走查可引用 | `lib/ui/showcase/` 9 个 section（list/card/form/badge/overlay/loading/glass/self_drawn）+ `showcase_page.dart:80`（PrismListView）；`adaptive_scaffold.dart:165,235`（kDebugMode 样张 destination，release 摇树）；`showcase_test.dart`；WALKTHROUGH「样张页 9 区块渲染」 | 一致 |
| 5. 迁今天 | ①全 Prism ②监听→录音→字幕→HUD ③日历星期/月名正常 ④textScaler 2.0 ⑤840 双栏 | `today_page.dart`（prism.IconButton:260 / Tooltip+PressSurface:267-273 / FilledButton:306 / Chip:587,599 / ActivityIndicator:109）；`calendar_panel.dart:26`（showFormSheet）+ `:115,154`（DateFormat E/yMMMM，M11 提前闭环）；`status_badge.dart:29`/`triage_badge.dart:60,73`（内部 MetaChip/TonalChip）；`today_page_test`/`calendar_test`（含英文 locale 用例 :117）/`recording_status_card_test`；textScale 测试 | 一致（②监听→HUD 真机段待手点） |
| 6. 迁归置 | ①全 Prism ②三分类流转照常 ③最新在前 ④textScaler 2.0 | `sort_page.dart:78`（SegmentedControl 标签带计数）、`:245`（DecorationListItem）、`:411`（showFloatingDialog 二次确认 + `_dangerButtonStyle:404-410` 明暗配对 dangerInk）、`:470-484`（自绘危险色倒计时条）；`sort_page_test` | 一致 |
| 7. 迁总结 | ①全 Prism ②生成→流式→落盘→通知 ③Markdown 明暗无紫色 ④补生成/周总结 | `summary_page.dart:208`（日/周 SegmentedControl）、`:796-906`（GptMarkdownTheme 显式接线：highlight/h1-h6/link/inlineCode/blockQuote/codeBlock/**checkbox/table/alert 逐项**——BACKLOG 环 7 P2 硬门槛已闭环）、`:966,993`（showFloatingDialog）、`:1002`（Banner info）；`summary_page_test:401`（M5 明暗各验+checkbox/table/alert 断言）、`:342`（复制 Banner info） | 一致 |
| 8. 迁搜索 | ①全 Prism ②命中高亮/分组/翻页 ③「包含最近删除」生效 ④textScaler 2.0 | `search_page.dart:87`（SearchField）、`:147-154`（ListRow + prism.Switch）、`:287`（NullStatus + Illustration.search）、`:39`（searchPageSize=50 分页不动）、`:447`（Card inert:true）；`search_page_test` | 一致 |
| 9. 迁设置 | ①全 Prism ②供应商增删改/测试连接/拉模型/指派照常 ③即时生效 ④两形态 | `settings_sections.dart:539-555`（玻璃档位 SegmentedControl，Key glass-mode）、`:558-645`（文字大小 PopupAnchor 五档）、`:245-310`（飞书接收目标 PopupAnchor+PopupMenu **4 选项**，DropdownButtonFormField 退役）；`settings_page.dart:134`（已保存 Banner info）；`settings_dialog.dart:35`（showFloatingDialog 960×640）、`:113`（左列 176）、`SettingsGroupId` 11 组（settings_sections.dart:36-48）；`settings_page_test`/`settings_dialog_test`/`llm_configured_provider_test` | 一致 |
| 10. 换弹窗 | ①全部弹窗 Prism ②逐窗盯最后一帧 ③Banner 顶部堆叠 ④textScaler 2.0 不溢出 | 弹窗映射全落地：`storage_path_row.dart:88,148,175,199`（showFloatingDialog，`:151` dismissible:false + `:318` LinearProgressIndicator）、`llm_providers_section.dart:114-124`（删除确认 dangerInk style）、`sort_page.dart:411`、`summary_page.dart:966,993`、`calendar_panel.dart:26`、`settings_widgets.dart:9-10`（InputDialog）；BannerLevel 全仓仅 info/error（grep 无 success/warning）；动画末帧属 M7 走查项 | 一致（②留用户走查） |
| 11. 迁子页 | ①两子页 Prism ②卡片转场 ③下载清单实时更新/断点续传 ④textScaler 2.0 | `segment_detail_page.dart:34`（`_transparent` 命名常量——裸色收敛样板）、`:187`（760 限宽）、PrismScaffold+ScaffoldBar；`models_page.dart` 同形态；`model_setup_panel.dart`（_EnvChip→TonalChip:149、ListRow、LinearProgressIndicator）；CardPageRoute 推入（`settings_dialog.dart:78-79` 先 pop 再 push、`today_page.dart:481`）；`segment_detail_test`/`models_page_test` | 一致 |
| 12. 迁HUD | ①浮出/字幕/计时 ②可拖 tap 不误触 ③show/hide 复用 ④无黑底 | `hud_sub_app.dart:66-81`（PrismApp 暗色、**不传 liquidGlass**=null 关玻璃 M3、delegates 全套无 Material）；`live_hud.dart`（Prism token、呼吸点琥珀档）；窗口机制未动（hud_window_bridge/keeper 变体通道保留推固定值，BACKLOG 环 12 P3 在案）；`live_hud_test`/`hud_window_root_test` | 一致（真机四条待用户手点，WALKTHROUGH 卡点） |
| 13. 清零 | ①grep 三项归零 ②全页走查 ③九包测试全绿 | ①`package:flutter/material.dart` import **0 处**（lib+test+integration_test）；go_router **0 处**；MaterialLocalizations 仅 4 处——3 处注释（run_app.dart:46、format.dart:3、app_localizations.dart:79）+ 1 处生成物模板常量（app_localizations.dart:88，gen-l10n 不可手改，BACKLOG 环 13 P3 在案，app.dart:97-98 已加防误用注释）②WALKTHROUGH 走查通过 ③3.50.0 下 483 全绿 + echo_core 189 + echo_summary 164（本次实测） | 一致 |
| 14. 追文档 | 文档与代码逐条一致 | 主检出四文档（AGENTS/docs-PRODUCT/DESIGN/CONTRIBUTING）已追平；本次核出 4 处文档偏差已修（见第五节） | 一致（修平后） |

## 二、零配置兜底核对

| 项 | PRODUCT 要求 | 代码证据 | 结论 |
|---|---|---|---|
| 玻璃双端默认 standard | macOS 与 Android 均 standard | `ui_prefs.dart:24`（`UiPrefs.defaults()` = GlassMode.standard）；`ui_prefs_provider.dart:25`（build 读 loadSync）；`app.dart:107`（liquidGlassOf watch） | 一致 |
| UiLocalizations 20 条 | 20 条映射自有 ARB 中英齐备 | `app_ui_localizations.dart:32-90`（back…submit 恰 20 条）；两份 ARB 键各 20/20（grep 实测）；`l10n_test:70-121`（中英 20 条非空 + delegate isSupported/load） | 一致 |
| 日历字符串 | 自有 ARB 或 intl DateFormat | `calendar_panel.dart` 用 `DateFormat.E/yMMMM` + `initializeDateFormatting`（:14、format.dart 幂等初始化 + 同步兜底）；MaterialLocalizations 4 用点已清零 | 一致 |
| prism_ui shader 资产 | 随包自带无配置 | git 引入进 pub 缓存（构建层面）；运行坑「flutter test 必须在包目录内」已入 CONTRIBUTING:118 | 一致 |
| 混排期过渡 | GlobalMaterialLocalizations 保留至清零步 | 已完成：app.dart:94-100 委托清单无 Material 委托、注释「环 13 清零」；hud_sub_app.dart:72-76 同；Material 主题桥已删（app.dart:112-114 注释） | 一致（PRODUCT 零配置表该行已补「已完成」标注） |
| 既有功能零配置项 | 全部不动 | packages 七包零改动（git status 无 packages/ 文件）；providers 契约语义未动 | 一致 |

## 三、拍板 4 项落地核对

| 拍板 | 落地证据 | 结论 |
|---|---|---|
| 1. Android 浮动 NavigationDock | `adaptive_scaffold.dart:221-264`（NavigationDock + insetOf 避让 + _DockBadges 角标）；`_mobileShell` 默认形态，固定 NavigationBar 无默认分支（仅异常回退口径） | 一致 |
| 2. 玻璃双端默认 standard | `ui_prefs.dart:24` + `settings_sections.dart:539-555`（三档可关=用户自救通道，M2） | 一致 |
| 3. 旧主题全删 | `theme.dart` 129 行仅 EchoColors/EchoPrismTheme/EchoFonts；grep EchoTheme/AppThemeVariant/EchoPalette/context.echo **0 处**（唯一残留=HUD 窗口协议层变体通道，TECH §3.9 明示保留推固定值、BACKLOG 环 12 P3 在案）；`test/app_test.dart:77` 的 moon 用例是「旧值不影响新主题」回归测试（合理）；integration_test moon 截图用例名不符实（BACKLOG 环 3b P3 在案） | 一致 |
| 4. 文字大小设置行 | `settings_sections.dart:558-645`（五档 null/0.85/1.0/1.25/1.5，PopupAnchor 自组，值文本 Text+Flexible 避 PopupValueText 断言坑）；`app.dart:104-106`（textScale + min/max 0.85/1.6）；持久化 `ui_prefs.json` 原子写 | 一致 |

## 四、语义色纪律（§2.2a）核对

| 检查项 | grep/代码结果 | 结论 |
|---|---|---|
| 库默认绿/橙（0xFF4CAF50/0xFFFF9800 系） | **0 处实引用**（仅 theme.dart:78-79 注释说明）；`LiquidGlassQuality` 等无涉 | 一致 |
| `AlertDialog(destructive: true)` | **0 处**（仅 2 处注释 + showcase 注释）；危险按钮全走 style 传 dangerInk（sort_page:404-410、llm_providers:113-124、summary） | 一致 |
| Banner success/warning 级 | **0 处**；全仓 BannerLevel 仅 `info`（settings_page:134、summary_page:1002、showcase）与 `error`（storage_path_row:224、showcase:178） | 一致 |
| 裸 Color(0x…) | 29 处总引用：EchoColors 定义处（合规）+ 自绘件深/亮档与透明底（合规例外）。其中 3 处透明 `Color(0x00000000)` 未收敛命名常量（today_page:272、calendar_panel:271、summary_page:379）——BACKLOG 环 13 P3 在案；segment_detail 已收敛为 `_transparent` 样板 | 一致（3 处 P3 在案） |

## 五、异常表核对（状态列本轮已如实更新，见 PRODUCT.md 改动）

| 编号 | 结论 | 依据 |
|---|---|---|
| M1 | 已实现（库内降级无代码）；降级观感走查待做 | UI.md §5.3 链无消费点 |
| M2 | **未验证**（Android 真机走查未做，必验项） | WALKTHROUGH 第 1 轮仅 macOS |
| M3 | 已实现 | hud_sub_app.dart 不传 liquidGlass |
| M4 | 部分——混排期已过；「每块可 revert 提交」未落实（79 文件未提交），见问题 P1-1 | git status |
| M5 | 已实现（含 BACKLOG 环 7 P2 的 checkbox/table/alert 三项，删桥后不落紫） | summary_page.dart:839-871 + summary_page_test:401 |
| M6 | 已实现 | 下拉/角标/Chip 全落地；dock 误触待 Android 走查 |
| M7 | 待走查（动画末帧人眼） | WALKTHROUGH 卡点 |
| M8 | 已实现（helpers 固定 textScaler 2.0→1.6 钳制口径，与 app.dart 对齐） | helpers.dart:118-131 + text_scale_test |
| M9 | 长期有效（锁 6c47901 未动） | pubspec/lock resolved-ref 一致 |
| M10 | 已实现（router_test 改写为导航状态测试；无深链依赖） | router_test.dart 头部 + grep 0 |
| M11 | 已实现（intl + grep 归零 + calendar_test 中英用例 :117） | — |
| M12 | 已实现（无 ThemeExtension 通道；明暗各验 app_test/summary_page_test；视觉走查留用户） | — |
| E1-E11 | 除 E11 不适用外全部已实现（行为层逻辑未动，呈现换 Prism），状态列已更新 | 代码 + 测试证据见第一节 |

## 六、WALKTHROUGH 与 PRODUCT 验收口径冲突检查

- 第 1 轮走查（macOS 真机 + CUA）通过路线与 PRODUCT 各环验收无矛盾；卡点（开始监听→HUD 手点、明暗切换视觉、玻璃动画末帧）在 WALKTHROUGH 中如实标注，与「待验证」状态一致。
- 走查结论「无 P0/P1 缺陷」与本次核对相符。

## 七、本次修平的文档差异（按环 14 口径，改文档不改代码）

1. **DESIGN.md §3.1**（主检出）：原文「壳层与页面读 `ViewScope.isMobileOf` 代替 MediaQuery 宽判断」与代码不符——实际页面宽屏判断（`page_layout.dart` 的 `isWideContent`，today/summary/settings 三处消费）仍用 `MediaQuery.sizeOf` 同 840 常量，仅壳层读 ViewScope。已修平为「行为等价、刻意保留」，并注明 TECH §2.5 原方案未落地。
2. **CONTRIBUTING「本机工具链」条**（主检出）：补「Flutter 必须 ≥3.50.0」（3.47.9 编不过 prism_ui，本次实测复现）。
3. **docs/PRODUCT.md Capabilities**（主检出）：`Flutter 3.47` → `Flutter 3.50（迁移轮起要求 ≥3.50）`。
4. **轮目录 PRODUCT.md**：异常表状态列从「设计中（迁移未开工）」按实现状态如实更新（E1-E11、M1-M12 逐条）；零配置表「混排期过渡」行补「已完成」标注。

## 八、问题清单（供总指挥派修；均为代码/流程，本次不改代码）

| 级 | 问题 | 位置 | 现状 |
|---|---|---|---|
| P1-1 | 环 3–14 全部代码（79 文件）堆在 worktree 工作区未提交，M4「每块一个可 revert 提交」粒度失效；合并前需分批提交（环 2 提交 80f5d69 只含依赖） | worktree git status | 流程/交付风险 |
| P2-2 | `_TextSizeDropdown` 的 `firstWhere` 无 orElse + `UiPrefs.fromJson` 不校验 textScale 取值区间：手写档位外值进 `ui_prefs.json`（如 0.7）→ 整页红屏（BACKLOG 环 9 P2 在案未修） | settings_sections.dart:596、ui_prefs.dart:46-50 | 待修 |
| P2-3 | 工具链版本无仓库内固定（无 .tool-versions/.fvmrc），新 shell/换机默认 3.47.9 全部测试编译失败——本次已修 CONTRIBUTING 提示（文档侧），可考虑加版本文件 | 仓库根 | 文档已修，版本文件可选 |
| P3-4 | 生产长列表（today/sort）仍普通 ListView，PrismListView 仅样张页——E6「SliverPrismList 等懒加载」建议未落地；量级内行为等价（搜索已分页 50） | today_page.dart:186、sort_page.dart:126,377 | 观察项 |
| P3-5 | 3 处裸 `Color(0x00000000)` 未收敛命名常量（segment_detail 已收敛，同法未推广） | today_page.dart:272、calendar_panel.dart:271、summary_page.dart:379 | BACKLOG 在案 |
| P3-6 | integration 截图 moon 用例名不符实（拍板 3 后与暗色截图重复） | integration_test/all_pages_screenshot_test.dart:96-111 | BACKLOG 在案 |
| P3-7 | 测试名残留 SnackBar（实现已是 Banner） | settings_page_test.dart:388 | BACKLOG 在案 |
| P3-8 | 生成物 `app_localizations.dart:85-91` 含 GlobalMaterialLocalizations 常量（gen-l10n 模板不可手改；app.dart 已加「勿用静态清单」注释） | app_localizations.dart:88 | BACKLOG 在案 |
| P3-9 | worktree docs 未同步主检出环 14 文档（合并流程事项，非内容问题） | worktree/docs | 合并时处理 |

## 九、本次核对的环境副作用（如实记录）

- 以 Flutter 3.50.0 运行 `flutter test` 时触发 `pub get`，刷新了 worktree `pubspec.lock`：删除 3 个已无依赖引用的残留传递包（go_router 18.0.2 / cupertino_ui / material_ui，共 24 行）——新 lock 与当前 pubspec.yaml（go_router 已删）一致，方向正确；保留与否由总指挥定。
- 3.47.9 下测试编译失败为预期（TECH §1.2 记录），非回归。

## 十、待验证清单（沿 WALKTHROUGH 第 1 轮）

- 环 12 四条验收 + 环 5 监听链路：开始监听 → 状态卡 → HUD 浮出（字幕/计时/可拖/无黑底）→ 停止（用户手点）。
- M7 动画末帧（玻璃闪烁/外框消失）、明暗视觉走查。
- M2 Android 真机：玻璃开启（standard）稳定性 + dock 误触观察项（拍板 1/2 必验）。
- M1 降级观感（设备不支持 shader 时）。

## 2026-11-24 变更注记（第 2 轮）

- 环 4「建样张」记录作废：样张页、测试与规格已整体下线（用户手点反馈）。
- 环 12「不传 liquidGlass = null 关玻璃」记录作废：HUD 现固定 `LiquidGlassQuality.standard`（透明窗无真模糊，壁纸经 tint 透出），并新增右上角置顶 pin（floating ↔ normal，默认置顶）。
- 桌面侧栏导航改 4 项 + 左下角设置入口（Android dock 仍 5 项）。以上述变更后代码为准。
