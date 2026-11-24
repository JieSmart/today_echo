# BACKLOG — prism-ui-migration 轮待办

> 只记「确认不修、留待后续环/后续轮」的事项；每行一条：现状、为何不修、后续处置建议。

- [ ] `UiPrefs.copyWith({double? textScale})` 的 null 语义无法把 textScale 重置回 null（跟随系统）：null 被 `??` 吞掉、等于不传。当前无调用点（环 9 设置「文字大小」行落地前），不修。重置场景建议：直接构造 `UiPrefs(glassMode: ..., textScale: null)`，或给 copyWith 加显式清除参数（如 `textScale: sentinel` 或拆 `clearTextScale()`）。

## 2026-11-24 追加（环 3b 审查 P3）

| 问题 | 位置 | 备注 |
|---|---|---|
| 桥消费点注释过时 | lib/ui/theme/theme.dart:312-313 | 注释写「壳层对未迁移 Tab 包桥」，实际桥已上移到 app.dart builder；清零步删桥时按注释找消费点会漏。修注释或清零步直接 grep 桥函数名 |
| closed 档阈值注释错 4px | adaptive_scaffold.dart:374 | 开放档条件 (W-58)/5+8≥84 → W≥438，注释写 442；closed 实为 W<438 |
| 角标 '9+' 宽度未参与居中 | adaptive_scaffold.dart:405-410 | 角标 left=itemCenter-8 仅当宽=16（count≤9）对中；'9+'（约 26px）中心右偏约 5px。可用角标中心锚定（LayoutBuilder 或固定 '9+' 半宽）或走查确认观感 |
| helpers._bridgeBuilder 不写 viewSizeProvider | test/helpers.dart:57-65 | pumpPage 下 ViewScope size 恒 Size.zero、isMobile 恒 true；当前页面测试无壳层消费点，惰性一致；将来若有 pumpPage 壳层测试会错位。补写入或注释注明 |
| dock closed 档无测试覆盖 | adaptive_test.dart | W<438 真机窄屏可达，公式已镜像库源码但无断言；可选补 360px 一档 |
| demo 临时目录累积 | lib/ui/demo/demo.dart:1113-1118 | DemoBackend 每次构造建 systemTemp 目录不清理；复用单例或 tearDown 清理 |
| integration 截图 moon 用例名不符实 | integration_test/all_pages_screenshot_test.dart:96-102 | AppThemeVariant.moon 已被忽略（拍板 3），desktop-today-moon-dark 等两用例与暗色截图重复；删或改名（环 14 追文档处理） |
| UiPrefs.copyWith null 语义 | lib/services/ui_prefs.dart | copyWith({double? textScale}) 无法重置回 null（跟随系统）；重置场景直接构造 UiPrefs 或加显式清除参数 |

## 2026-11-24 追加（环 5 审查 P2/P3）

| 问题 | 位置 | 备注 |
|---|---|---|
| flutter test 必须从包目录运行 | 运行环境（非文件） | workspace 根跑 flutter test 会构建空资产束，prism_ui shader（ink_sparkle.frag）缺失致按钮按压系用例误红；实测 today_page_test 从根跑红、从 apps/today_echo 跑 482 绿。CONTRIBUTING/ENV.md 固定「flutter 系包测试必须在包目录内运行」 |
| prism_ui 6c47901 按钮 disabled 翻转框架级断言脆弱点 | prism_ui common_button.dart:599-604 + press_surface.dart:149-159 | onPressed null↔非 null 跨帧变化 + 特定重建时序触发 Flutter framework `assert(!_dirty)`（debug 崩）。生产树 PrismApp 壳实测不触发，但理论存在同型时序风险。后续环所有页面测试一律 pumpPage（PrismApp 壳）规避；环 7「生成中禁用」按钮落地时走查 Android debug 真机验证一次 |
| 排序胶囊 arrowDownUp 图标移除 | today_page.dart:599-604 | 旧图标是静态装饰不随状态翻转，当前态由文案表达，信息无损失；走查记录注明视觉降级；上游 Chip 支持 leading 或自组时再补 |
| 6 处裸 Color(0x...) | today_page.dart:272、calendar_panel.dart:271、recording_status_card.dart:162/164/197 | 透明填充/录音深底白，属自绘件例外边缘；环 13 清零 grep 口径需豁免或收敛为命名常量 |
| ActivityIndicator semanticLabel 硬编码中文 ×2 | today_page.dart:109、clip_card.dart:330 | 补 ARB key（loadingTranscript）替换 |
| initializeDateFormatting 失败无恢复 | calendar_panel.dart:44-68 | zh/en 数据内建实际不可达失败；可失败时允许重试 |
| 日历格 36×36 触控偏小 | calendar_panel.dart:276-277 | 存量（旧实现同尺寸）；Android 触控走查项，必要时随环 10 调大 |

## 2026-11-24 追加（环 6 复检 P3）

| 问题 | 位置 | 备注 |
|---|---|---|
| pumpPageNoSettle 未配 min/maxTextScale | test/helpers.dart:118-131 | 与 pumpPage 的 0.85/1.6 不一致；未来该路径做 textScale 测试会与真 app 行为不符，补相同参数 |
| textScaler 测试对钳制失效无区分度 | sort_page_test.dart:176-193 | 600/360 宽+无钳制 2.0 均不溢出；可加「按 1.6 渲染」直接断言或注明 |
| 互斥让位/收起即暂停无测试 | sort_page_test.dart:195-228 | clip_card 同款缺口（既有惯例）；补「两行先后播放、后者让位」互斥测试 |
| 行内播放键 40×40 < 44×44 | sort_page.dart:280-283、clip_card.dart:364-366 | 既有产品决策非本轮引入；若 44 是硬口径两处一起改，否则 UI.md 备注桌面例外 |
| _dangerButtonStyle 描边 45% 半透明 vs _jadeButtonStyle 100% | sort_page.dart:662-691 | 风格观察项，走查确认观感 |

## 2026-11-24 追加（环 7 审查 P2/P3）

| 问题 | 位置 | 备注 |
|---|---|---|
| gpt_markdown checkbox/alert 环 13 紫风险（P2，环 13 删桥前硬门槛复核项） | summary_page.dart:837-850 styleSheet 只配 blockQuote/codeBlock | 未列字段里真正会「紫」的是 checkbox（`- [ ]`）：CheckboxStyle 未设 checkedColor 时走 Material checkbox 默认 colorScheme.primary，当前桥兜底是琥珀无紫，**环 13 删桥后落 fallback M3 紫**；alert（`[!NOTE]`）默认 GitHub 固定色（tip 绿 0xFF1A7F37/warning 橙 0xFF9A6700）与 §2.2a 纪律相邻。prompt 用「【肯定】」前缀低概率触发，但 LLM 自由输出不可控。处置：环 13 删桥前在 GptMarkdownStyleSheet 补 checkbox/table/alert 三项显式色（或定硬门槛复核），alert 需定是否算「库默认绿/橙」禁令范围 |
| M5 断言未覆盖 linkHoverColor/highlightColor/bodyStyle height 1.8/brightness 随动（P3） | summary_page_test.dart:403-427 | 补四处断言，任何接线错误即红；brightness 参数当前无渲染消费（字段全显式覆盖），断言需注意不写死 |
| 「重新生成」按钮 OutlinedButton.icon 非 UI.md 层级（P3） | summary_page.dart:895-900 | UI.md §4.5 定「重新生成」为 TonalButton；换 TonalButton 或记录偏离理由 |
| 「去归置/回今天」Tab 切换、周生成 disabled 态无直接断言（P3） | summary_page_test.dart | 补两个小断言：back-to-today 后 currentTabIndexProvider==0；周生成中 onPressed==null |
| _WeeklyDayDot 裸 Color(0x00000000)（P3） | summary_page.dart:378 | 改 Colors.transparent（material show 补项）或注明豁免 |

## 2026-11-24 追加（环 9 审查 P2/P3）

| 问题 | 位置 | 备注 |
|---|---|---|
| textScale 档位外值无回落会整页红屏（P2） | settings_sections.dart:596 + ui_prefs.dart:46-50 | `_TextSizeDropdown` firstWhere 无 orElse；fromJson 对 textScale 不校验取值区间。修：firstWhere 加 orElse 回落跟随系统，或 fromJson 白名单/钳制（与 app.dart min/max 0.85/1.6 同口径） |
| 飞书接收目标下拉无测试（P2） | settings_sections.dart:266-313 | 菜单打开/checked/选中写回 feishuReceiveIdType 全链路未覆盖（同族 assign/玻璃/文字下拉都有测试）；补一条 `_CaptureRepo` 模式用例 |
| 指派选择器空选项时可按压无响应（P3） | llm_providers_section.dart:500 | 旧版 enabled:false 灰显禁用语义更明确；DropdownAnchor 加 enabled 分支或禁用 tooltip |
| EchoStepper FittedBox 大字号下按钮可能 <44（P3 备案） | settings_widgets.dart:168-171 | 取舍合理（旧版溢出）；走查看大字号步进器难点则改「仅文字区收缩」 |
| 测试名残留 SplitRow（P3） | settings_page_test.dart:276 | 改名「设置行窄宽度与大字号下折行不溢出（ListRow）」 |

## 2026-11-24 追加（环 10 审查 P3）

| 问题 | 位置 | 备注 |
|---|---|---|
| 进度弹窗 dismissible:false 无测试 | storage_path_row_test.dart | 进度框点 barrier 断言不关闭——防错关键行为无用例，改坏不红 |
| textScaler 弹窗专项只覆盖设置弹窗 | text_scale_test.dart:119-131 | 确认/危险/输入/进度/失败弹窗无专项（低优先，库 AlertDialog 自带滚动兜底） |
| 「无 Material Dialog」断言仅一处 | settings_dialog_test.dart:94 | sort/summary/storage/llm 弹窗补 `find.byType(Dialog) findsNothing` 回归防护 |
| 进度弹窗 Esc 可关的栈顶风险（存量） | storage_path_row.dart:148-163 | 非环 10 引入；pop 前确认进度弹窗 route 仍在（持有 route 引用或 popUntil），非本轮阻塞 |
| 下载进度条 jade→primary 视觉变化 | model_setup_panel.dart:1030-1037 | 注释声明「下载=主动」合理；走查确认观感后回填 UI.md §4.7 进度条色约定 |
| 测试名残留 SnackBar | settings_page_test.dart:388 | 已是顶部 Banner，改名追平 |
| 飞书链接弹窗主操作非最后 action | summary_page.dart:958-979 | 「关闭」在最后被 isDefault 高亮；如需复制为主操作交换顺序或手传 FilledButton，走查定 |
| 960 大弹窗无液态玻璃 | settings_dialog.dart:93-99 | showFloatingDialog 只包 SurfaceScope，玻璃是 AlertDialog 组件内才有；总指挥已批准口径，走查确认 glass 档观感 |

## 2026-11-24 追加（环 11 复检 P3）

| 问题 | 位置 | 备注 |
|---|---|---|
| 「无降噪文件」用例断言与注释不对称 | segment_detail_test.dart:159-163 | 补「降噪版」禁用侧 onPressed==null 与 glyph isNull 断言 |
| 同型裸 Color(0x00000000) 另有 3 处 | today_page.dart:272、calendar_panel.dart:271、summary_page.dart:379 | 环 3-10 文件，环 13 清理时与 segment_detail 同法（命名常量+注释） |

## 2026-11-24 追加（环 12 审查 P3）

| 问题 | 位置 | 备注 |
|---|---|---|
| HUD 呼吸点/计时琥珀显式档与主窗 scheme.primary 色差 | live_hud.dart:144-153、231-237 | 走查确认观感；需要时 HUD 呼吸点改从 scheme.primary 派生、仅呼吸档保留 recordingDeep |
| HUD textScale 跟随系统、主窗偏好无来源 | hud_sub_app.dart:69-77 | 两窗字号可能不一致；记录为遗留，主窗默认字号可配置时再接同一 provider |
| HUD 测试未锁 mono/tabular 字体特征与表面视觉 | test/hud/live_hud_test.dart | 补 1-2 条断言（计时 fontFeatures tabularFigures、悬浮块 BoxDecoration 色与圆角）防回归 |
| themeVariant 通道去留（观察） | hud_window_keeper.dart:36,155 | 保留通道推送固定值无泄漏；环 13 评估去留，本轮不动 |

## 2026-11-24 追加（环 13 审查 P3）

| 问题 | 位置 | 备注 |
|---|---|---|
| 3 处裸 Color(0x00000000) 未按口径收敛 | today_page.dart:272、calendar_panel.dart:271、summary_page.dart:379 | 与 segment_detail 同法统一为文件级命名常量+注释（环 14 顺手） |
| .arb 死文案 themeVariantDesc/themeLamp/themeMoon | app_zh.arb:780-782、app_en.arb:780-782 | 拍板 3 后无消费点；下轮删键（echo_core AppSettings.themeVariant 字段保留兼容） |
| gen-l10n 模板 localizationsDelegates 惰性雷区 | app_localizations.dart:85-91 | 生成物不可手改；app.dart 显式清单旁加注释「勿用静态清单」防误用 |
| 日历面板自建 intl 初始化与 format.dart 冗余 | calendar_panel.dart:44-62 | 改用 format.dart 的 initDateFormats/同步兜底，删面板自建状态降维护面 |
| 显式配色测试未含 checkbox/alert/table 真实渲染 | summary_page_test.dart:401-490 | 富文本种子加三段并断言渲染不抛、关键色出现 |

## 2026-11-24 追加（第 2 轮：HUD 玻璃/置顶 + 设置左下角 + 样张下线）

| 问题 | 位置 | 备注 |
|---|---|---|
| stackedBanners 生产接线无测试锁定 | app.dart:110（原条目随样张删除被整行移除，此缺口仍有效） | `stackedBanners: !isMobile` 无断言；可补 839/840 断点切换用例 |
| HUD pin 触控区 28×28 低于 §6 的 44 下限 | live_hud.dart pin 按钮 | HUD 300px 紧凑窗、macOS 鼠标点击，与「结束本段」等 HUD 按钮同口径豁免；如真机手感差再放大 |
| 收缩态设置入口 tooltip 已补、自动化断言未加 | adaptive_scaffold.dart `_SidebarSettingsButton` | Tooltip 已包（收起态可读屏/悬停识别）；如需可在 adaptive_test 补收起态断言 |
| ~~启动恢复监听时 HUD 不浮出（竞态）~~ **已修（2026-11-24）** | hud_window_keeper.dart init | keeper 基线非 stopped 时主动补一次 show；真机验证：`open` 启动后 HUD 自动浮出（window 6462 layer=3） |
