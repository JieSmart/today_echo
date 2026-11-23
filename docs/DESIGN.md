# Design — 今日回响

本文档从已落地代码反推本应用的视觉设计系统。所有 token 与规则均可在代码中找到出处；绿色仅限青瓷一族、无多色渐变、琥珀=录制与主动、不使用 Material 风格设计语言等视觉承诺由本文档统一维护（2026-10-14 原型方向裁决后全面更新，裁决记录见 §7.5）。

> §7 记录了 `docs/今日回响 产品设计原型/`（2026-10-14 新增的可交互设计原型）给出的下一版视觉方向与差异清单；§1–6 描述的是当前已落地代码的设计系统，两者冲突之处以 §7.5 裁决台账为准逐项裁决。

---

## 1. 设计理念

- **安静**：界面平时近乎无彩——暖纸灰或深夜蓝黑底上只有墨色文字与发丝线，App 常驻后台但不抢注意力（`apps/today_echo/lib/ui/theme/theme.dart` 文件头注释）。
- **纸感**：亮色主题是暖纸灰 `#F1EEE8`，像一本纸上的日记；界面语言是「描边块 + 行式列表 + 留白」，不使用 Material 风格设计语言（不用其投影卡片、tonal 色彩与默认组件气质）。
- **状态即颜色**：颜色是状态信号而不是装饰。琥珀 `#E2A75C` 出现，就代表「正在录音 / 主动操作 / 可交互选中」；青瓷出现，就代表「监听 / 确认」（语义细分见 §2.8）。
- **名字的意象**：「今日回响」——一天的声音在夜里回响成文字；这一意象由暗色主题的夜墨底与总结正文的衬线「誊写」质感承载（`EchoColors.night` 族、`EchoFonts.serif`），不做单独的整页换肤（2026-10-16 裁决移除「回响 · 极光」皮肤，见 §7.5）。

---

## 2. 色彩系统

唯一定义处：`apps/today_echo/lib/ui/theme/theme.dart` 的 `EchoColors`（色值）与 `EchoPalette`（语义 token，按「主色调变体 × 亮暗」解析）。

### 2.0 两套主色调变体（2026-10-19 落码，对齐原型 Tweaks「主色调」）

用户在「设置 → 外观 → 主色调」二选一，选择持久化在 `AppSettings.themeVariant`（`AppThemeVariant.lamp` / `AppThemeVariant.moon`，默认 lamp）：

| 变体 | 强调色族 | 结构色 | 出处 |
|---|---|---|---|
| **灯下誊写** `lamp`（默认） | 琥珀 `#E2A75C`（亮色 Ink 档 `#8A5F26`） | 夜墨 `#0D1015` / 暖纸 `#F1EEE8` | 原型 `:root` |
| **月浸靛青** `moon` | 月色靛青 `#8FAEDC`（亮色 Ink 档 `#3F5C8C`） | 月夜 `#0C1017` / 冷纸 `#EDEFF5` | 原型 `html[data-theme="moon"]` |

- **只换色族，不换版式**：`EchoTheme.light/dark({variant})` 用同一套 `_build`，变体只决定 `EchoPalette` 的 token；亮暗仍跟系统。
- **页面取色统一走 `EchoPalette`**：`context.echo.accent`（实心/装饰）、`accentOnSurface`（底上的文字/图标：暗色=本色、亮色=Ink 档）、`accentDeep`、`onAccent`（实心底上的文字）、`bg`/`panel`/`surface`/`ink`/`inkMuted`/`hairline`/`line`/`inkBlock`。页面不再直接取 `EchoColors.paper/night/recording` 等结构色。
- **青瓷/青灰/红不随变体**：它们是状态语义色（监听·确认 / 处理中 / 危险），跨两套变体共享。
- **HUD 独立窗同样跟随**：HUD 子窗（desktop_multi_window 独立 engine）从创建参数/主题推送读变体，用 `EchoTheme.dark(variant:)` 建窗（HUD 永远暗色）。
- 变体差异覆盖：交互主色（`ColorScheme.primary`）、录制与主动操作色、亮暗底与分层、发丝线、录音状态卡的墨黑块。

### 2.0.1 月浸靛青 token（`EchoColors.moon*`）

| Token | 值 | 用途 |
|---|---|---|
| `moonAccent` | `#8FAEDC` | 月浸靛青的 accent（录制·主动+交互选中态），对 `moonNight` 8.4:1（原型 `html[data-theme="moon"]` 完全一致） |
| `moonAccentDeep` | `#7697C9` | 深一档（原型 `--accent-deep`） |
| `moonAccentInk` | `#3F5C8C` | 亮色文本档（对 `moonPaper` 5.9:1） |
| `moonOnAccent` | `#101A2C` | 实心 accent 底上的文字（对 accent 约 8:1） |
| `moonNight` / `moonPanel` / `moonSurface` | `#0C1017` / `#131824` / `#19202B` | 月夜底 / 侧栏分层 / 卡片分层（原型 bg/panel/surface） |
| `moonInk` / `moonMuted` | `#E8EBF2` / `#A8AEBB` | 暗色正文 / 次要文字（原型 ink/ink2） |
| `moonLineSoft` / `moonLine` | `#222936` / `#293240` | 暗色发丝线 / 主描边（原型 line-soft/line） |
| `moonPaper` / `moonPaperInk` / `moonPaperMuted` | `#EDEFF5` / `#171B24` / `#5E6675` | 亮色冷纸底 / 正文 / 次要文字（原型 moon `--paper` 族的暖纸对位；正文与次级均 ≥5:1） |
| `moonInkBlockDark` / `moonInkBlockLight` | `#101722` / `#1A2433` | 录音状态卡「录音中」墨块底（暗/亮） |

### 2.1 品牌 / 状态色（亮暗通用，2026-10-14 裁决后）

唯一定义处：`apps/today_echo/lib/ui/theme/theme.dart` 的 `EchoColors`。暗色族直接用主值（对夜墨底 ≥7:1），亮色暖纸底用 Ink 档（≥4.5:1）：

| Token | 值 | 用途 |
|---|---|---|
| `EchoColors.seed`（琥珀） | `#E2A75C` | `ColorScheme.fromSeed` 的种子色 = 交互主色：选中态、链接、开关、搜索命中高亮。2026-10-14 裁决后交互态不再用靛紫，seed 与 `recording` 同值（`theme.dart` 注释）。**只做交互态，不做装饰** |
| `EchoColors.recording`（琥珀） | `#E2A75C` | 录制 · 主动操作：录制点、波形、计时、主按钮、待确认徽标（录制与主动语义，2026-10-14 裁决取代旧红橙） |
| `EchoColors.recordingDeep` | `#C98F45` | 琥珀深一档（暗色选中态描边、按下态） |
| `EchoColors.recordingInk` | `#8A5F26` | 琥珀的亮色文本档（对 paper 4.8:1） |
| `EchoColors.jade`（青瓷） | `#8FBBA9` | 监听 · 确认 · 成功：监听中胶囊、「已确认·正事」徽标、确认按钮（唯一豁免的绿色系，用户裁决保留） |
| `EchoColors.jadeDeep` | `#477462` | 青瓷的亮色文本/描边档（对 paper 4.6:1） |
| `EchoColors.slate`（青灰） | `#97A1B2` | 处理中：降噪就绪中、处理中胶囊、重试徽标 |
| `EchoColors.slateInk` | `#626C7D` | 青灰的亮色文本档（4.6:1） |
| `EchoColors.danger`（红） | `#B58585` | 最近删除徽标、到期倒计时、彻底删除按钮 |
| `EchoColors.dangerInk` | `#945151` | 危险色的亮色文本档（5.1:1） |
| `EchoColors.error` | `#B3261E` | 失败徽标与错误文字（Material error 语义通道） |
| `EchoColors.speakerPalette` | 五色 | 说话人标签循环色（`.spk1–.spk5`：`#9FB4C7/#A9C4B4/#C9B48A/#B7A9C7/#C7A9A9`），低饱和不抢状态色 |

### 2.2 亮色（暖纸灰）

| Token | 值 | 用途 |
|---|---|---|
| `EchoColors.paper` | `#F1EEE8` | 亮色底：`surface` / `scaffoldBackgroundColor` |
| `EchoColors.paperInk` | `#1C1B18` | 亮色正文墨色（`onSurface`）；**同时是录音状态卡「录音中」时的墨黑块底色**（现经 `EchoPalette.inkBlock` 提供，月浸靛青变体用 `moonInkBlockLight`） |
| `EchoColors.paperMuted` | `#6F6B63` | 亮色次要文字（`onSurfaceVariant`） |
| `EchoColors.paperHairline` | `#1A1C1B18`（10% 墨色） | 亮色发丝线（`outlineVariant` / divider） |

### 2.3 暗色（夜墨，对齐原型「灯下誊写」）

| Token | 值 | 用途 |
|---|---|---|
| `EchoColors.night` | `#0D1015` | 暗色底：`surface` / `scaffoldBackgroundColor` |
| `EchoColors.nightInk` | `#E9E6DD` | 暗色正文（`onSurface`，暖象牙） |
| `EchoColors.nightMuted` | `#A8ACB4` | 暗色次要文字（`onSurfaceVariant`，原型 ink2） |
| `EchoColors.nightFaint` | `#8B929E` | 暗色三级灰（原型 ink3 `#787E88` 的 AA 提亮档：对 night 6.1:1） |
| `EchoColors.lineSoft` | `#232933` | 暗色卡片/发丝线描边（`outlineVariant` / divider，原型 `--line-soft`） |
| `EchoColors.line` | `#2B323E` | 暗色主描边（输入框/悬浮块边界，原型 `--line`，比 surface 亮一档） |
| `EchoColors.surfaceDark` | `#1B212B` | 暗色分层底（卡片/描边块，原型 surface） |
| `EchoColors.sidebarDark` | `#141920` | 宽屏侧栏底（比 night 略浅半档） |

### 2.4 分层底色（`EchoTheme._build`，已中和 Material You tonal 残留）

`ColorScheme` 的 surfaceContainer 系列已被整体中和为中性灰阶——亮色不发灰、暗色不发紫，分层不再带 Material You 的紫灰 tint（`theme.dart` 注释）。分层与侧栏底色现由 `EchoPalette` 提供（灯下誊写：`panel`=暖纸本体、`surface`=白；月浸靛青：`moonPanel`/`moonSurface`），页面不再直接取单一变体常量：

| 场景 | 亮色 | 暗色 |
|---|---|---|
| 卡片（cardTheme） | `palette.surface`（灯下誊写 = `Colors.white`） | `palette.surface`（`#1B212B` / 月浸靛青 `#19202B`） |
| 宽屏侧栏（`adaptive_scaffold.dart` 取 `context.echo.panel`） | 暖纸本体 / 冷纸本体 | `#141920` / 月浸靛青 `#131824` |
| `surfaceContainerLowest` | `palette.bg` | `palette.bg` |
| `surfaceContainerLow` | `palette.panel` | `palette.panel` |
| `surfaceContainer` / `High` / `Highest` | `palette.surface` | `palette.surface` |

### 2.7 品牌字体（`EchoFonts`，2026-10-14 引入）

唯一定义处：`apps/today_echo/lib/ui/theme/theme.dart` 的 `EchoFonts`；资产注册在 `apps/today_echo/pubspec.yaml`（`assets/fonts/`）：

| 家族 | 字重 | 用途 |
|---|---|---|
| `NotoSerifSC`（衬线） | 400 / 600 | 页面大标题、日期、「总结」Markdown 正文（「誊写」质感） |
| `JetBrainsMono`（等宽） | 400 / 500 / 600 | 时间戳、计时、时间区间、数字（+ `tabular figures`） |

取用处一律带 `fontFamilyFallback`（`serifFallback`/`monoFallback`），字体未注册时回退系统字体。



### 2.8 用色规则

1. **琥珀 = 录制与主动操作**（2026-10-14 裁决，取代旧「红橙只属录音中」）：录制点、波形、计时、主按钮、待确认徽标。监听中/暂停/停止一律回到 `onSurfaceVariant` 灰（`recording_status_card.dart` 的 phase→accent switch）。
2. **琥珀 = 交互选中态**（§7.5 裁决，取代旧「靛紫做交互态」）：选中、开关 on 态、滑块/进度、命中高亮都落在琥珀一族；`theme.dart` 已把 `ColorScheme.primary` 显式指向琥珀（亮 `recordingInk` / 暗 `recording`），Material 消费端不再出现紫灰。不做纯装饰。
3. **绿色仅限青瓷一族**：`jade`/`jadeDeep` 只用于监听·确认·成功语义；其他任何场景不引入绿色（用户 2026-10-14 裁决豁免青瓷）。
4. **无多色渐变**：进度条、按钮、文字不用渐变；进度强调从头到尾单一琥珀（`model_setup_panel.dart` 的 `_ProgressBar` 填充色）。
5. 界面元素优先取 `ColorScheme` 语义角色（`surface` / `onSurfaceVariant` / `outlineVariant` / `primaryContainer`…）与 `context.echo`（`EchoPalette`）的变体感知 token，不要硬编码 hex；硬编码 hex 只允许出现在 `EchoColors` 一处定义里（`theme.dart`，2026-10-16 起 Aurora 删除后为唯一定义处）。需要随主题变体切换的强调色/结构色一律经 `EchoPalette`，不要直接取 `EchoColors.recording` 等单一变体的常量。
6. **亮色用 Ink 档**：暗色族状态色直接上暖纸底对比度不足，亮色取 `recordingInk`/`jadeDeep`/`slateInk`/`dangerInk`。


### 2.9 应用图标（2026-10-19）

「录音墨块」概念：墨黑圆角方块 + 居中五根琥珀呼吸声纹，取自产品两个签名元素——录音状态卡的墨块（§4.2）与原型 `.wave` 呼吸声纹（`styles.css`，五根条高度 45/75/100/65/85%、宽 2 间距 2.5 比例）。

- 配色只用 token：底 `EchoColors.paperInk` `#1C1B18`、声纹 `EchoColors.recording` `#E2A75C`（对比约 7:1，16px 菜单栏尺寸可辨）。
- macOS（`AppIcon.appiconset`）：圆角方块（半径约 22.5% 边长）+ 透明四角，尺寸 16–1024 全套同名文件。
- Android（`mipmap-*dpi/ic_launcher.png`）：全出血方形，声纹居中在中心安全区内，圆形裁形不伤内容；48–192 五密度。
- 图标为生成产物（脚本渲染，4 倍超采样），修改设计需重生成全套，不手改单张 PNG。

---

## 3. 版式与布局

定义处：`apps/today_echo/lib/ui/widgets/page_layout.dart` 与 `apps/today_echo/lib/ui/adaptive/adaptive_scaffold.dart`。

### 3.1 断点与宽度

| 常量 | 值 | 含义 |
|---|---|---|
| `wideContentBreakpoint` / `wideLayoutBreakpoint` | **840** | 进入宽屏版式的最小宽度（侧栏 + 多栏内容），两处断点刻意保持一致 |
| `maxContentWidth` | **1120** | 页面内容最大宽度；更宽的屏幕两侧留白，阅读行宽不膨胀（`PageFrame` 居中限宽） |
| `pageGutter` | 24（宽屏）/ 16（窄屏） | `PagePadding` 统一水平留白 |
| `desktopWindowContentWidth/Height` | 1536 × 1050 | macOS 首次启动默认窗口内容尺寸（旧默认 1024×700 的窗口记忆由原生侧一次性迁移：仅当记忆 frame 外框与旧默认外框差在 ±4pt 容差内才改写为新默认——外框口径换算经 chromeHeight，用户自调尺寸不动；`MainFlutterWindow.swift` 的 `migrateLegacyFrame`，Dart 侧镜像常量 `page_layout.dart`） |

### 3.2 宽屏骨架（≥ 840）

- **常驻侧栏**：`AdaptiveScaffold` 左侧 216px 品牌侧栏（中性底色取 `context.echo.panel`：亮 = 暖纸本体，暗 = `#141920` / 月浸靛青 `#131824`，不用 `surfaceContainerLow` 的紫灰 tint），顶部是品牌区（`audioWaveform` accent 图标 + 产品名衬线 w600），下方是**自绘行式导航**（`_SideNavItem`：16px 图标 + 文字同行、行高 ≥ 44、选中 = 浅底圆角胶囊 + accent 图标、右侧小号 accent 数字角标，Semantics selected 可达），底部常驻隐私注记（lock 图标 + 两行小字）。不用 `NavigationRail`——其「图标在上 label 在下」的胶囊形态与原型 `.side-nav` 不同。侧栏是常驻主导航，不是手机的旋转。
- **内容区单列**：与原型一致，宽屏内容区也是一列、限宽居中——
  - 今日页：内容 `maxWidth: 720`（`PageFrame`），页头一行（衬线日期 22px w600 + 日期切换小箭头 + 状态胶囊 + 总结按钮推到行尾；实现是 `FittedBox.scaleDown > ConstrainedBox(minWidth: 可用宽) > min Row(spaceBetween)`——1× 字号下缩放比为 1 日期不缩小，textScaler 2.0 时整行收缩不溢出；不要用定宽 `SizedBox`（恒定缩小）或 `Spacer`（FittedBox 子级无界约束断言））→ 副标题 → 连续记录行（仅今天、N>0 时，见 §4.2.3）→ 横幅 → 过滤胶囊 → 内联状态卡 → 时间线（`today_page.dart`）；过滤胶囊行尾是排序胶囊（`_FilterChip` + `arrowDownUp` 12px 图标，显示当前态「最近在前/最早在前」，点击翻转）——时间线**默认最近在前**（最新片段置顶），可切回正序（早 → 晚）；录制中的 LiveClip 永远置顶，排序只作用于已存片段（2026-10-23 用户要求）；
  - 搜索页：内容 `maxWidth: 720`，搜索框 → 「包含最近删除」开关行 → 建议行 / 结果列表（结果列表底部有「加载更多」分页脚，`search_page.dart`）；
  - 设置页：两组分栏，左右各一个 `Expanded`，中缝 32px（`settings_page.dart` 的 `_SettingsColumns`），分栏之后是**通栏**的隐私分组——隐私流向图横排要整行宽度，塞进半列只能纵排或被裁切；这是 Android / 窄屏的全屏形态，桌面宽屏（macOS ≥840）走设置弹窗（§4.9）；
  - 首启引导 / 「设置 → 本机语音模型」页：内容 `maxWidth: 720` 限宽居中（`onboarding_page.dart`、`models_page.dart`；模型页为标准 Scaffold + AppBar，跟随系统亮暗、无整页换肤，2026-10-16 裁决）。
- **阅读行宽**：Markdown 正文限制 680px 居中（`summary_page.dart`）；片段详情整页限宽 760px（`segment_detail_page.dart`）。

### 3.3 窄屏骨架（< 840）

- 底部 `NavigationBar`（今日 / 总结 / 搜索 / 设置），单栏上下排。
- 页面留白 16；窄屏整体可滚动（文字放大 200% 时状态栏与时间轴一起滚动不溢出，`today_page.dart` 注释）。

### 3.4 等宽数字（tabular figures）

所有会随时间/数值变化的数字一律加 `FontFeature.tabularFigures()`，避免跳动：

- 时间轴行的时钟列（固定 56px 宽列 + tabular figures，`today_page.dart` `_TimelineTile`）；
- 录音中的大号计时（`headlineSmall` + tabular figures，`recording_status_card.dart`）；
- 设置页所有 trailing 数值（分钟数、时刻、保留天数、剩余空间，`settings_page.dart`）;
- 搜索结果命中句的时间戳与天组头（`search_page.dart` `_ClipHitCard` / `_DayHeader`）；
- 今日页「连续记录 N 天」读数（`today_page.dart` `_StreakLine`）。

### 3.5 导航目标

四个 tab（今日 / 总结 / 搜索 / 设置）图标用 Lucide（`house` / `fileText` / `search` / `settings`），每个图标按钮/导航图标都带 `semanticLabel`。

---

## 4. 组件语言

### 4.1 描边块（基础容器）

「细描边块」替代投影卡片：1px `outlineVariant` 边框 + 圆角 + **无投影**（`elevation: 0`）。

- 设置分组：`BorderRadius.circular(16)` + `Border.all(outlineVariant)`，组标题在块外（`titleSmall` + w600 + `onSurfaceVariant`，上 24 下 8 间距）——`settings_page.dart` `_SettingsSection`；
- 录音状态卡（平时态）：`BorderRadius.circular(20)` + `Border.all(outlineVariant)`，内边距 20——`recording_status_card.dart`；
- 播放器条：radius 16 + outlineVariant 描边——`segment_detail_page.dart` `_PlayerBar`；
- 术语表块：radius 16 描边 + 内边距 12，内放 InputChip。

### 4.2 录音状态卡：状态即颜色（`recording_status_card.dart`）

| 状态 | 容器 | 录制点（10px 圆） | 其他 |
|---|---|---|---|
| 录音中 | **墨黑块** `palette.inkBlock`（灯下誊写 `#1C1B18` / 月浸靛青 `#101722`），无边框，radius 20 | **accent** `palette.accent`（灯下誊写 `#E2A75C`） | 标题白色 w600；右侧大号计时白色 `headlineSmall` + tabular figures；波形 accent；按钮底白 12% + 白图标；波形下方右对齐「结束本段」（见下） |
| 监听中 | 暖纸底 + 描边 | 暖灰常亮（`onSurfaceVariant`） | 波形用主色（accent 族，亮色 ink 档） |
| 已暂停 | 暖纸底 + 描边 | `outlineVariant` | 显示暂停原因（`onSurfaceVariant`） |
| 已停止 | 暖纸底 + 描边 | `outlineVariant` | — |

波形（`live_waveform.dart`）：48 根 3px 宽、2px 间距的电平条，高 40；录音中 `palette.accent`（灯下誊写 = 琥珀）、监听中 `scheme.primary`（同为 accent 族，亮色取 ink 档）；无人声也保持 4% 低矮基线，让用户确认麦克风在工作。录音中还有「还有 N 段待处理 + 立即处理」的后处理行（白 70% / `onSurfaceVariant` + TextButton）。录制中在波形下方另有独立一行**右对齐**的「结束本段」`TextButton.icon`（14px `square` 图标、`white70`、紧凑密度，Key `card-finish-segment`；收尾当前片段、不打断监听，与 HUD 的同名按钮对齐——HUD 侧按钮见 §4.2.1，主窗大开关继续承担「停止监听」）。不放标题行——计时 + 开关是定宽集群，textScaler 2.0 + 360px 窄宽实测右溢出 118px（收紧间距 / 字号补不回），故独立成行右对齐保住不溢出（`recording_status_card_test.dart`、`text_scale_test.dart` 固化）；监听 / 暂停 / 停止态不显示。

### 4.2.1 录制 HUD 小窗（`ui/hud/live_hud.dart`，独立窗口形态）

开始监听后弹出的常驻迷你窗（300×250，官方实验性 windowing API 独立窗口，非主窗收起；无系统标题栏与边框——经 `windowHandle` + objc `setStyleMask:` 改 Borderless，见 `hud_window_root.dart`，只剩自绘圆角纸面）：

- 结构：状态行（8px 状态点 + 标题 + 录制中的等宽大号计时）→ 26px 实时电平波形 → 最近两行转写（`LiveUtterance.text`，来自引擎的流式识别、时间升序取末尾两条；单行省略、partial 行尾不加光标——紧凑窗省空间，完整时间线在主窗「今天」页；空时占位文案；暂停时改为暂停原因）→ 底部按钮行；点按本体无动作，恢复主窗只走右下「打开主窗口」按钮（2026-11-11 用户定：别「点哪儿都回主窗」），pan 起手整窗拖动（见下「窗口限制」）。
- 底部按钮行：左侧「结束本段」（仅录制中，`square` 图标，`onSurfaceVariant`，收尾当前片段不打断监听）+ 右侧「打开主窗口」。「结束本段」包 Wrap（textScaler 放大按按钮折行，不横向溢出）。**不放「停止监听」**（2026-10-21 移除，BACKLOG W4）：300px 窄窗按钮并排时一次误触 = 之后所有天静默无录音，代价过高且冗余——托盘菜单与主窗大开关均有入口。
- 视觉：暗色 `surfaceDark` 底 + `lineSoft` 描边 radius 16，亮色 `paper` 底 + `paperHairline` 描边，无投影；HUD 窗常暗色（自带 MaterialApp 壳）。
- 语义色同 §2.8：琥珀只出现在录制点 / 录制计时，青瓷只出现在监听点。
- **窗口形态（2026-11-09 重写，desktop_multi_window 独立子窗）**：无边框、**窗口背景透明**（描边卡片外真透出桌面，透明配方见 CONTRIBUTING「多窗口备注」——关键是 `FlutterViewController.backgroundColor` 默认黑必须清）、**置顶**（floating level，推翻 2026-10-15 windowing 轨道「不能置顶」的被迫取舍）、全屏应用之上可见（canJoinAllSpaces + fullScreenAuxiliary）、无系统红叉（关闭走「停止监听」——入口在托盘菜单 / 主窗，状态回 stopped 自动隐藏窗）、不可拖边缩放（固定 300×250）、默认摆主屏右上角、移动方式**整窗可拖**（pan 起手经窗口私有通道 `today_echo/hud_window/startDrag` → AppKit `performDrag`，主线程执行；不用 `isMovableByWindowBackground`——原生拖动会在 pan 达到 touch slop 前吞掉移动事件，松手合成的 tap 会误触按钮）。手势竞技场语义（2026-11-11 起）：本体不挂 tap，原地松手无动作、恢复主窗只走右下按钮；位移超 touch slop 后 pan 胜出拖窗；按钮（结束本段 / 打开主窗口）无位移点击照常，从按钮上起手拖动也拖窗。

### 4.2.2 「今天」页录制中的片段卡 LiveClip（`today_page.dart` `_LiveClip`，原型 .clip.is-live）

时间线顶部的正在录制片段卡，实时字幕的主呈现处（HUD 只取末尾两行，这里负责完整近况）：

- 容器与结构：accent 6% alpha 底 + 45% alpha accent 描边、radius 14（`context.echo.accent`，录制语义见 §2.8）——等宽时钟（tabular figures，文字放大 200% 时先省略、保行不溢出）+ `LiveBadge`（accent 13% 底小胶囊 + 5px accent 点，`triage_badge.dart`）→ 等宽计时（w600 + tabular）→ 28px `LiveWaveform` → 实时转写行 → 说明行（13px mic 图标 + `onSurfaceVariant` 小字）。
- **转写行数上限**：行数随片段时长无上限增长，卡内只显示最近 **6 行**（`maxVisibleLines`，`today_page.dart`；完整文字稿在片段详情页）。HUD 同理只取末尾两行。
- 转写行（`_LiveTranscriptLine`，原型 TLine）：等宽时间戳（tabular）+ 说话人标签（`surfaceContainerHigh` 底 radius 5、字色取 `speakerPalette` 循环；实时阶段一律「说话人 1」，分离在录完后做）+ 文本；**partial 行用正文色（更亮）+ 末尾闪烁光标**（`_BlinkingCaret`），已定稿行用 `onSurfaceVariant`。
- 实时字幕未就绪（未选型号或所选型号文件不齐，实时字幕模型已目录化自选）且没有字幕行时，说明行从「实时转写中…」改为补全指引「实时字幕未启用：模型未安装，可在「设置 → 本机语音模型」补全。」（`liveTranscriptUnavailable`）；已有行（真实识别 / Demo 脚本模拟）则保持原说明。

### 4.2.3 「今天」页连续记录行（`today_page.dart` `_StreakLine`，2026-11-09）

今日页副标题下的**低调一行**，只在 `isToday` 且 N>0 时出现（N=0 返回 `SizedBox.shrink()`，不空占位、不指责）：

- 结构：13px `flame`（Lucide）+ 5px 间距 + `bodySmall` 小字「连续记录 N 天」（Key `today-streak`）；全部取 `onSurfaceVariant`（近乎无彩，不是状态色、不抢录音/监听语义），数字加 `FontFeature.tabularFigures()`（§3.4），单行 `TextOverflow.ellipsis` + `Flexible`，textScaler 放大不溢出。
- 不用琥珀 / 青瓷 / 红：这是一条阅读用的读数，不是录音或确认状态（§2.8「状态即颜色」不触发）。

### 4.3 行式列表

列表不用卡片，用「留白分隔 / 发丝线」：

- **行内左右分置**（`ui/widgets/split_row.dart` 的 `SplitRow`）：左簇贴左、右簇贴右，同一行垂直居中；放不下（窄宽度 / 文字放大）时右簇换到下一行并保持右对齐，左簇先按可用宽折行，不产生 RenderFlex 溢出。设置页各行、「下载内容」清单与搜索页「包含最近删除」开关行（左 `labelMedium` 文案、右 `Switch`，`search_page.dart`）共用。**不要用 `Wrap(alignment: spaceBetween)` 实现左右分置**——Wrap 的 spaceBetween 要求子级自然宽，子级一旦撑满可用宽（如包一层 `Align` 让折行时也靠右）就每次必折行，行会退化成上下两行 / 行宽参差居中（2026-10-20 用户走查发现「下载内容」与设置项全变上下两行）。
- **今日时间轴**（`today_page.dart` `_TimelineTile`）：透明 `Material` + `InkWell`（radius 12），行内边距 `vertical: 14, horizontal: 4`，行与行之间只靠留白分隔，无卡片无分隔线。结构：56px 时钟列 → 时长（`bodyLarge` w600）+ 错误信息（`EchoColors.error`）→ `StatusBadge` → 18px `chevronRight`（`outline` 色）。
- **搜索结果**（`search_page.dart`，2026-10-21 追平）：按天分组——`_DayHeader` 天组头（`titleSmall` w600 + `onSurfaceVariant` + tabular figures，天倒序、最新在前）→ 片段命中卡片 `_ClipHitCard`（描边块：`surfaceContainerLow` 底 + `outlineVariant` 描边 radius 14；衬线标题 + 时长/说话人小字 +「N 处命中」琥珀数字（`accentOnSurface` + tabular figures）；命中句行 = 等宽时间戳 + `_HighlightedText` 命中词**加粗 + 主色**，行间发丝线分隔，先展示前 2 句、点击展开全部，逐句可点进片段详情定位）。列表底部分页脚 `_ResultListFooter`：还有下一页给居中 `OutlinedButton`「加载更多」（加载中换 16px 2px 细环并禁用，翻页失败保留按钮可重试），拉完换「没有更多结果了」小字（`labelSmall` + `onSurfaceVariant`）。
- **转写句子列表**（`segment_detail_page.dart` `_TranscriptList`）：ListTile，当前播放句高亮为 `primaryContainer` 50% alpha（radius 12）；说话人标签用 container 色循环（`primaryContainer` → `secondaryContainer` → `tertiaryContainer` → `surfaceContainerHighest`，radius 6）。
- **说话人进度带**（`ui/widgets/speaker_timeline.dart` `SpeakerTimeline`，2026-10-23）：把一段录音按总时长等比铺成 14px 的**播放进度带**（`surfaceContainerHigh` 底轨 radius 3），每句转写画成对应说话人色的色块（`speakerPalette` 五色循环，未归属句用 `onSurfaceVariant` 35% alpha 中性灰；radius 2，最窄 3px 保可见；近零宽不画）。**点按 / 横向拖动带上任意位置按比例 seek**，播放中画 2px 琥珀（`scheme.primary`）播放头跟随进度。**不设说话人图例**——31 分钟嘈杂片段曾分离出 57 个说话人，累计时长图例会变成一整墙不可用（2026-10-23 用户走查裁决）。入口与播放语义（2026-10-23 用户走查：**不要打开新页面，就在这里播放**）：「今天」片段卡片展开态文字稿上方 = **卡内就地播放**——播放器懒建（首次点带才装载，降噪版优先），点 / 拖任意位置即从该时刻出声；带左 13px 播放/暂停小键**常驻**（未播过点它 = 从头播；播过暂停后点它 = 原地续播），带右端等宽 tabular 数字「当前进度 / 总时间」（如 `0:42 / 3:12`，2026-10-23 用户走查），收起卡片即暂停；`nowPlayingCardIdProvider` 单实例互斥（播另一张卡时前一张自动让位）；「回放」按钮仍进详情页。片段详情页转写列表上方 = 就地 seek（带左不设小键，播放键在播放条上）；详情页另有头部元信息行——等宽 `09:00 – 09:03` 时间段 + 总时长；带定位跳入（`?t=` > 0，搜索命中）即自动播放。

### 4.4 状态徽标（`apps/today_echo/lib/ui/widgets/status_badge.dart`）

小圆角胶囊（radius 999，padding `h8 v2`，`labelSmall`），文字徽标为主；中性状态底为 `surface` + 1px `outlineVariant` 细描边，不再用 `surfaceContainerHighest` 的紫灰 tint（`status_badge.dart` 注释）：

| 状态 | 底 | 字 |
|---|---|---|
| 待处理 / 已降噪 | `surface` + `outlineVariant` 描边 | `onSurfaceVariant` |
| 已转写 | `primaryContainer` | `onPrimaryContainer`（唯一带主色底的徽标） |
| 失败 | `EchoColors.error` 12% alpha | `EchoColors.error` |

### 4.5 首启引导与模型安装面板（`onboarding_page.dart`、`model_setup_panel.dart`，2026-10-16 按原型重做）

引导页（隐私说明 → 授权 → 模型下载三步）与「设置 → 本机语音模型」页共用 `ModelSetupPanel`，整页跟随系统亮暗的标准 EchoTheme、内容限宽 720 居中，版式对齐原型 `screens-onboard.jsx` / `screens-settings.jsx` 的 `.ob-steps` / `.envline` / `.tiers` / `.dl-wrap` / `.ob-foot`。「回响 · 极光」整页皮肤（AuroraBackground / AuroraRing / AuroraText / AuroraButton）已移除（§7.5），总量级下载状态由聚合进度条承载；2026-10-16 稍后在档位卡片与下载进度块之间新增「下载内容」逐文件清单（见下），与聚合进度条并存。颜色一律取 `ColorScheme` 语义角色与 `EchoColors`（§2.8）：琥珀 = 主动（下载按钮、进度条、推荐 tag、正在下载 / 校验中的文件行），青瓷 = 确认 / 成功（环境通过、已装 tag、下载完成、已完成的文件行）。

- **步骤指示**（`_StepHeader`，原型 .ob-steps）：引导页页头只有三步指示、无返回箭头——20px 圆圈（圈内等宽数字 + tabular figures）+ 步骤名 + 步骤间 40px 发丝线；已完成 = 青瓷对勾 + 青瓷 12% 淡底，当前 = 琥珀描边数字（`scheme.primary`），未来 = 灰（`outlineVariant` 描边 + `onSurfaceVariant`）；青瓷取暗 `jade` / 亮 `jadeDeep`。Semantics 读出「第几步 / 共几步：步骤名」；整行 FittedBox.scaleDown + minWidth（同今日页页头手法），textScaler 2.0 / 长文案整体收缩不溢出。
- **引导正文与 ob-foot 操作行**：模型步 = 衬线大标题（`headlineSmall` w600 + `EchoFonts.serif`）+ lead（`onSurfaceVariant`）+ `ModelSetupPanel`（`leading` 参数承载「上一步」，`footer` 追加「开始使用」，Key `onboarding-finish`）；「上一步」等弱按钮一律放正文底部（左 quiet 按钮 + spacer + 右主按钮，`_ObFoot` / `_ActionRow`，FittedBox.scaleDown + minWidth 整行缩放不溢出）；步与步 250ms AnimatedSwitcher 过渡。
- **环境 chips 行**（`_EnvLine` / `_EnvChip`，原型 .envline）：内存 / 剩余空间 / 下载源三枚小胶囊（radius 8 + `outlineVariant` 描边）+ 行尾「重新检查」TextButton（Key `env-recheck`，检查中 / 下载中禁用）；chip 前置 12px 级别图标——ok = 青瓷对勾、warning = 琥珀警（`scheme.primary`）、blocked = 红（`scheme.error`）、检查中 = 12px spinner；Wrap 排布，长 chip 允许折行不横向溢出。
- **档位卡片**（`_TierCards` / `_TierCard`，原型 .tiers/.tier）：面板宽 ≥640px 四张并排（max 档 2026-11 加入，`Row` + `Expanded` 均分、`IntrinsicHeight` 等高，Row stretch 在无界高度里会断言）、窄屏单列；每张卡 = 档位全名 + 「已安装 / 推荐」小 tag（radius 5、青瓷 / 琥珀 12% 底 + 同色 30–35% 描边，已装 = 青瓷、推荐 = 琥珀）+ 等宽体积（JetBrainsMono + tabular figures）+ 三条要点（11px check 图标 + `onSurfaceVariant` 小字）；max 档卡在体积下方另有一行说明（`tierDetailLine`，11px `onSurfaceVariant`——环境推荐不会自动推荐 max，这行是其唯一的「桌面推荐」标注，不用推荐 tag 的琥珀语义）；选中 = 青瓷 45% alpha 描边 + 8% 淡底，未选中 = `surfaceContainerHigh` 底 + `outlineVariant` 描边，radius 13；下载中锁定切换（onTap 置 null）；Semantics button + selected。
- **「下载内容」清单**（`_ManifestList` / `_ManifestRow`，2026-10-16 新增）：选中档位将下载的文件清单，位于档位卡片与下载进度块之间——小节标题（`titleSmall` w600 + `onSurfaceVariant`，下 8 间距）+ 描边块（radius 13 + `outlineVariant` 描边）内行式列表，行间发丝线分隔（暗 `EchoColors.lineSoft` / 亮 `outlineVariant`，末行无线），行内边距 `h16 v9`、行 Key `model-file-$i`。每行左右两簇（`SplitRow`、spacing 12，放大字号时右簇折到下一行右对齐，不溢出）：左 = 模型种类名（11.5px w500）+ 文件名小字（11px `onSurfaceVariant`），右 = 状态字（11.5px w500）+ 等宽计数（JetBrainsMono + tabular figures）。状态即颜色：待下载 = `onSurfaceVariant` 弱化、正在下载 / 校验中 = 琥珀（`scheme.primary`，主动）、已完成 = 青瓷（暗 `jade` / 亮 `jadeDeep`）+ 状态字前 12px check。等宽计数：待下载给总量、有 `.part` 断点给「已收 / 共」续传态、下载中给实时「已收 / 总量」、校验中 / 已完成给总量。显示 / 隐藏：未选档、清单为空或全部已完成（已装档位无需下载）时整节隐藏，不制造噪音；可见时自带与下方进度块的 12px 间距。取数：下载快照属于选中档位时用快照的逐文件实时状态，否则用按磁盘现状标注的清单（`ModelManager.manifestFor`，与 `install` 首快照同源）。
- **下载进度块**（`_DownloadBlock` / `_ProgressBar`，原型 .dl-wrap/.dl-bar）：`surfaceContainerHigh` 底 + `outlineVariant` 描边 radius 12 的描边块，两行 + 5px 细条——行 1 状态标题（正在下载 / 正在校验 / 已暂停 / 失败）+ 右侧等宽「已收 / 总量」，中间 5px 进度条（`outlineVariant` 轨道 + 琥珀 `scheme.primary` 填充，300ms AnimatedContainer），行 2 速度 · 剩余时间 + 右侧百分比——其中速度行文字 0.5s 节流上屏（`_SpeedLine`：一次性 Timer + 待显缓存，值回退取消、挂载时直显当前值），进度条、字节计数与百分比仍每个快照实时；完成态收敛为一行：青瓷对勾 + 「下载完成 · sha256 校验通过」+ 总量。总量级进度由聚合进度条承载、逐文件状态由「下载内容」清单承载；Semantics label + value（已收 / 总量）。
- **操作行**（`_Actions`）：标准 `FilledButton.icon`（暂停 / 继续 / 重试 / 开始或切换档位下载，Key `model-pause` / `model-resume` / `model-retry` / `model-start`）+ 可选 footer；切换档位时下方给出「新档下载完成后旧档自动删除、期间仍用旧档转写」说明（`onSurfaceVariant` 小字），失败错误用 `scheme.error` 小字（Key `model-error`）。
- **实时字幕模型小节**（`_LiveAsrSection` / `_LiveAsrOptionRow`，2026-11 随实时字幕目录自选与伪流式选项定稿）：档位已装且不在档位下载中时显示在操作行下方的描边块（`surfaceContainerHigh` 底 + `outlineVariant` 描边 radius 16，Key `live-asr-section`），标题行 20px `captions` 图标（青瓷）+ `titleSmall` w600 标题 + 12px `onSurfaceVariant` 说明，下方目录逐型号一行（`SplitRow` 左右分置，行距 `vertical: 6`）：左 = 型号名（`bodyMedium` w600）+ 12px 说明（`onSurfaceVariant`），右 = 状态与动作——使用中 = 青瓷 `labelMedium` w600「使用中」+ 16px `trash2` 删除（`onSurfaceVariant`），已装未用 = `OutlinedButton`「设为使用」（Key `live-asr-select-$id`）+ 删除，未装 = `OutlinedButton.icon`「下载 · 体积」（Key `live-asr-install-$id`），该型号下载中 = 18px `pause` 暂停按钮、左簇换 220px 青瓷 4px 细进度条 + 等宽「% · 已收 / 总量」（tabular figures）；伪流式行免下载、恒为已装态（无下载按钮）；同一时刻只有一个型号在下载，其余行的下载按钮禁用。

### 4.5.1 隐私流向图（`ui/widgets/privacy_flow.dart`）

隐私流向图（麦克风 → 降噪后音频 → 本机「音频不出第三方」→ 仅文字 → 你配置的大模型）在首启引导第 0 步与设置页「隐私 · 一直在你眼前」两处出现，是全应用唯一的隐私承诺图示。**任何窗口尺寸与字号下都必须完整可见**——它说明的是「音频不出第三方」这条红线（正式转写默认发用户自部署的识别服务，见 PRODUCT.md），被裁掉一半等于没承诺。

- **版式由自身可用宽度决定，不读窗口宽度**：`LayoutBuilder` 实测后二选一。宽度够（≥ 688pt × 文字缩放）**且**三段说明实测行数都不超过 6 行时横排；否则改纵向堆叠（原型 `.phone .pflow`：向下箭头与标签同行、说明用 `privacyFlowLocalDescCompact`）。
- **横排**：三条固定宽 `SizedBox` 按 3:4:3 分宽（本机节点说明最长），之间是 104pt 的箭头列（`arrowRight` + 居中标签），外层 `IntrinsicHeight` 让三张描边块等高。用固定 `SizedBox` 而不是 `Expanded`：`IntrinsicHeight` 按父级可用宽估高，`Expanded` 子级实际更窄，估出的高度偏小会把文字截掉。
- **纵向**：三张节点按整行宽铺满，箭头为 `arrowDown` + 标签的 `Wrap`（窄处自动折行）。
- **禁止**用固定节点宽 + 横向滚动（2026-10-20 之前的做法）：流图嵌在 720px 引导正文或设置页半列时右半截会被裁掉，而 macOS 滚动条默认不可见，用户根本发现不了还有内容。设置页因此把隐私分组从双列之一改成**分栏之后的通栏**（§3.2）。

### 4.6 按钮

| 层级 | 组件 | 场景 |
|---|---|---|
| 主要确认 | `FilledButton`（图标用 18px Lucide） | 空态「立即生成」、对话框「好」 |
| 次要操作 | `OutlinedButton`（无图标）/ `OutlinedButton.icon` | 倍速切换、重新生成、打开飞书链接、搜索「加载更多」、片段卡「重新转写」（2026-10-28，见下） |
| 行内/弱操作 | `TextButton` | 「立即处理」、取消、复制链接 |
| 大开关 | `IconButton.filledTonal` | 录音状态卡的麦克风/停止按钮（录音中底改白 12%） |
| 播放 | `IconButton.filled` | 片段详情的播放/暂停 |
| 输入框 | `InputDecorationTheme(border: OutlineInputBorder())` | 全局统一描边输入框（`theme.dart`） |

片段卡「重新转写」按钮（`clip_card.dart`，Key `retranscribe-clip`，2026-10-28）：已确认正事卡展开操作区里与「反悔 / 删除」并排的 `OutlinedButton.icon`（12px `audioLines` 图标，与行内其他操作按钮同款）；进行中禁用并把图标换成 12px 细环 spinner（`EchoColors.slate`，strokeWidth 1.6）+ 文案「转写中…」；失败在按钮下方用 `bodySmall` + `EchoColors.danger` 红字给出原因（「重新转写失败：{error}」，l10n `retranscribeFailed`），按钮随即恢复可再试——旧文字稿保留在卡上原位，不切错误态。文案取 l10n `retranscribeClip` / `retranscribing`。

### 4.7 其他全局约定

- AppBar：透明背景、`elevation: 0`、`scrolledUnderElevation: 0`、`surfaceTintColor` 透明、标题左对齐（`theme.dart`）。
- 空态：居中列 = 40px Lucide 图标（`scheme.outline` 色）+ 8/12px 间距 + `onSurfaceVariant` 文案 + （可选）行动按钮（`today_page.dart` / `summary_page.dart`）。
- 图标统一 Lucide（`lucide_icons_flutter`）；所有图标按钮带 `semanticLabel`/tooltip；对比度 ≥ AA；支持字号放大到 200% 不溢出（见 `today_page.dart` 注释）。

### 4.8 总结页「每日 / 本周回响」视图切换与周视图（`summary_page.dart`，2026-11-09）

总结页顶部新增安静的**行式分段**切换（`_ViewToggle`），默认「每日」；切换只换页内容、不动日期与导航：

- **分段控件**：两个 `Expanded` 描边块（radius 8、`vertical: 8` 内边距）：选中 = `palette.accent` 描边 + `palette.accent` 字 + w600，未选中 = `scheme.outlineVariant` 描边 + `onSurfaceVariant` 字；两段间 8px 间距。不引入新色、不用 Material `SegmentedButton` 的默认胶囊气质（§6 第 3 条）。
- **周视图 `_WeeklyBody`**：标题「本周回响 · M月D日—M月D日」+ `onSurfaceVariant` 小字说明 → 一周七天的**打点行**（`_WeeklyDayDot`，周一到周日；有日总结 = `palette.accent` 实心 8px 圆点，无 = `Colors.transparent` 底 + `outlineVariant` 描边空心点；星期简称中文「一二…日」、英文单字母）→ 已有周总结的 Markdown → 操作按钮。
- **周总结 Markdown**：与日总结**同一套衬线渲染**（`GptMarkdown` + `EchoFonts.serif` / `serifFallback`、`height: 1.8`、680px 限宽居中，§2.7 / §3.2），Key `weekly-summary-markdown`；没有周总结时给 `bodySmall` + `onSurfaceVariant` 空态小字。
- **生成按钮**：`FilledButton.icon`（Key `generate-weekly`），底 `palette.accent`、字 `palette.onAccent`，14px `feather` 图标；生成中禁用并换 14px 细环 spinner + 「正在生成…」；未生成时文案「生成本周回响」、已生成时「重新生成本周回响」。生成失败文案在打点行与周总结正文之间以 `scheme.error` 小字显示（净化后的用户语言，PRODUCT.md 总结链路）。

### 4.9 桌面设置弹窗（`ui/pages/settings/settings_dialog.dart`，2026-11）

宽屏（macOS ≥840）点侧栏「设置」不再进全屏 tab，而是弹出**双栏对话框**（`adaptive_scaffold.dart` 的入口分流；Android / 窄屏保持全屏设置页 `settings_page.dart`，两者共用同一批分组构建函数 `settings_sections.dart`）：

- **壳样式对齐日历 Dialog 先例**（`today/calendar_panel.dart`，§4.1 / §6.3）：`Dialog` **elevation 0、radius 16、`outlineVariant` 1px 描边、无投影**——不用 Material 投影层级，容器层级靠描边表达；底色 `scheme.surface`。设计尺寸 960×640（`ConstrainedBox` 限宽限高，小屏按可用空间收缩），`insetPadding` 水平 48 / 垂直 40。
- **内部结构**：左列分组导航（176px，侧栏 `_SideNavItem` 同款行式条目——图标 + 文字同行、选中浅底胶囊，`Semantics` selected 可达）+ 右栏内容（选中分组的完整 `SettingsSection` 描边块，与全屏页同源，§4.1 的 `_SettingsSection` 词汇即 `settings_widgets.dart` 的 `SettingsSection`）；支持 `initialSection` 直达某分组（总结页「去配置」直达大模型接口）。
- 弹窗走根 Navigator（`showDialog` 默认 `useRootNavigator: true`）；弹窗内打开「本机语音模型」子页前先关弹窗（避免弹窗压住子页，`storage_path_row.dart` 注释）。

---

## 5. 两套主题：何时亮、何时暗

- **跟系统**：`MaterialApp` 同时注册 `theme: EchoTheme.light(variant:)` 与 `darkTheme: EchoTheme.dark(variant:)`；`themeMode` 由 `TodayEchoApp` 构造参数传入、默认 `ThemeMode.system`（`apps/today_echo/lib/ui/app.dart`）。**主色调变体**（灯下誊写 / 月浸靛青）由用户设置 `AppSettings.themeVariant` 决定（设置 → 外观 → 主色调，见 §2.0）；亮暗本身仍完全跟随系统，App 内不提供亮暗手动开关。
- **亮色（暖纸灰 `#F1EEE8`）**：白天线下开会、MacBook 常亮桌面的主场景。
- **暗色（深夜蓝黑 `#14161A`）**：晚上回看「今天干了什么」的场景——产品定位就是「夜里回响成文字」，系统切暗色时 App 自然进入夜色。
- **例外**：
  - 加载中 / 出错的过渡态 `MaterialApp` 只注册亮色主题（`app.dart`）。

---

## 6. 反例清单（明确不要做）

1. **不要绿色（青瓷一族除外）**——用户明确不喜欢绿色；2026-10-14 裁决：唯一豁免是青瓷一族（`jade #8FBBA9` / 亮色 `jadeDeep #477462`），只用于监听·确认·成功语义，其他任何状态/图表/徽标仍不引入绿色。
2. **不要双色/多色渐变**——进度条、按钮、文字都不用渐变；进度强调从头到尾单一琥珀（`model_setup_panel.dart` 的 `_ProgressBar` 填充色）。
3. **不使用 Material 风格设计语言**——AppBar 与 Card 的 elevation 一律 0；容器层级用「1px outlineVariant 描边 + 16–20px 圆角」表达，不用阴影。内容列表用行式 + 留白/发丝线，不用 `Card` 包每一行。`ColorScheme` 只是实现底座（token 的取色通道），不是视觉方向：不接受 Material You 的 tonal 紫灰 tint（见 §2.4 的中和处理）、不用 Material 的投影层级与悬浮感、组件气质一律向「纸面 + 墨 + 发丝线」收敛。
4. **不要 FAB**——导航只有宽屏侧栏与窄屏底栏，页面内不放悬浮按钮；主要动作用 FilledButton / IconButton.filledTonal 放在固定位置。
5. **状态色不得当装饰**——2026-10-14 裁决后的语义：琥珀（`recording` 琥珀 `#E2A75C`，亮色文本档 `recordingInk`）= 录制与主动操作；青瓷 = 监听与确认；红（`danger`/`dangerInk`）= 最近删除与危险；交互选中态也走琥珀一族（`seed` 已换 `#E2A75C`，代码中已无靛紫 token，见 §2.8 第 2 条）。其余界面保持近乎无彩。
6. **不要硬编码散落的 hex**——品牌色/状态色只允许在 `EchoColors`（`theme.dart`，含 `speakerPalette` 说话人五色）一处定义，页面代码一律取 `ColorScheme` 语义角色或 `EchoColors` 常量。
7. **不要让数字跳动**——所有随时间变化的数字必须加 `FontFeature.tabularFigures()`（见 §3.4）。
8. **不要用暗色 token 直接上亮色**——暗色族状态色（琥珀/青瓷/青灰/红）对暖纸底对比度仅 1.8–2.7:1，亮色一律用对应 Ink 档（`recordingInk`/`jadeDeep`/`slateInk`/`dangerInk`，均 ≥4.5:1）。

---

## 7. 设计原型方向（`docs/今日回响 产品设计原型/`）

2026-10-14 新增的可交互 HTML 原型（React + Babel，无构建依赖，浏览器直接打开 `index.html`）。它对齐 2026-10-13 定稿的产品调整（实时转写、三分类、点击才总结），并给出下一版界面结构与视觉方向。实现新功能界面时以它为交互行为基准。**2026-10-14 第二轮：原型方向已按 §7.5 裁决落码（见各页面与 theme.dart），§7.4 的差异清单已定案。**
**2026-10-19 口径修正**：原型中的「降噪前置开录 / 降噪就绪中」等待态与当前实现不符——本版本在片段录完后统一降噪，不存在该等待态（见 PRODUCT.md 录音链路）。原型里的这个演练场景仅作视觉参考，不要据此实现暂停原因或横幅。

### 7.1 原型形态

- **双端并排**：macOS（菜单栏胶囊 + 红绿灯主窗口 + 常驻侧栏，关窗隐藏到菜单栏、录音继续）与 Android（前台服务常驻通知 + 底部导航），可单看或并排对比。
- **五页面**：今天（时间线 + 实时转写）/ 归置（待确认 + 最近删除）/ 搜索 / 总结 / 设置；手机端「总结」从底部导航里省去（入口在「今天」页头）。
- **演练场景**（Tweaks 面板切换）：常规 / 降噪未就绪（监听等待态）/ 磁盘空间不足（暂停并解释）/ 无可总结片段（空态）。
- **首启引导三步**：隐私说明 → 麦克风与通知授权 → 模型下载（档位选择 + 下载进度）。

### 7.2 视觉语言：「灯下誊写」

默认主题 **灯下誊写**（`styles.css` `:root`）：夜墨底 `#0D1015` + 暖象牙文字 `#E9E6DD`，双强调色语义——

| 语义 | 色 | 用途 |
|---|---|---|
| 灯色琥珀（录制 · 主动） | `#E2A75C`（accent） | 录制中胶囊、实时转写行、进行中时间戳、主按钮、演示徽标 |
| 青瓷（监听 · 确认） | `#8FBBA9`（jade） | 监听中胶囊、「已确认·正事」徽标、「是正事，参与总结」按钮、成功提示 |
| 处理中 | `#97A1B2`（slate） | 处理中/降噪就绪中胶囊 |
| 危险 | `#B58585`（red） | 「最近删除」徽标、到期倒计时、彻底删除按钮 |

辅助色：说话人标签五色循环（`#9FB4C7 / #A9C4B4 / #C9B48A / #B7A9C7 / #C7A9A9`，低饱和不抢状态色）；总结 Markdown 用衬线字体 + 「纸色」`#DDD9CF` 呈现「誊写」质感。备选主题 **月浸靛青**（`html[data-theme="moon"]`）：底色不变，accent 换月色靛青 `#8FAEDC`。品牌字体：标题/衬线 Noto Serif SC，正文 Noto Sans SC，时间戳与数字 JetBrains Mono（等宽）。

### 7.3 关键界面行为（与产品链路一一对应）

- **实时转写**：「今天」页顶部「正在录制」卡片逐字出现（光标闪烁），静默 3 分钟自动结束转「处理中」；处理中卡片说明「实时 + 整段兜底，本机区分说话人中」。
- **三分类**：待确认卡片展开文字稿 + 「是正事，参与总结 / 不是正事」双按钮；最近删除带到期倒计时进度条、恢复 / 立即彻底删除。
- **总结**：待生成（参与片段清单 + 「这次请求发送了什么」面板：✓ 文字稿 ✓ 术语表 ✕ 音频 ✕ 文件路径）→ 三步生成动画 → Markdown 视图 + 可选飞书发布。空态明确「未调用模型」。
- **设置**：模型档位（低 Paraformer small / 中 SenseVoice 推荐 / 高 Qwen3-ASR 0.6B）、大模型接口（Anthropic Messages 协议端点）、飞书、术语表、保留策略、磁盘阈值、仅充电时后处理、外观（主色调：灯下誊写 / 月浸靛青）、隐私说明常驻。

### 7.4 与 §1–6 现行系统的差异清单（已全部裁决，见 §7.5）

原型在视觉方向上与已落地代码曾有六项差异，2026-10-14 用户裁决后按下列结论落码：

1. **青瓷绿 vs 无绿色**：~~保留 / 换灰 / 换靛紫待定~~ → **已裁决：按原型保留**（用户拍板「按照原型来做」）。青瓷 `#8FBBA9` 做监听/确认的正向状态色，§6 反例第 1 条改写为「绿色仅限青瓷一族」；亮色主题用深青瓷 `jadeDeep #477462` 保 AA。
2. **暖琥珀 vs 红橙**：**已裁决：琥珀 = 录制与主动操作**。`recording` 红橙 `#C9412E` → 琥珀 `#E2A75C`（附 `recordingDeep`/亮色文本档 `recordingInk #8A5F26`）。
3. **暗色为默认**：原型默认夜墨底是演示叙事；实现仍按 §5 跟系统，但暗色 token 全面对齐原型（night `#0D1015`、nightInk `#E9E6DD`、nightMuted `#A8ACB4`、分层 surfaceDark `#1B212B`）。
4. **信息架构五页**：**已落地**——今天/归置/总结/搜索/设置五 tab（`router.dart` BranchIndex），「归置」页承载三分类。
5. **字体系统**：**已落地**——Noto Serif SC（Regular/SemiBold，衬线）与 JetBrains Mono（3 字重，等宽）资产已注册（`EchoFonts`），标题/总结正文用衬线、时间戳/计时用等宽。
6. **默认主题漂移（原型工件内部矛盾）**：`index.html` 的 TWEAK_DEFAULTS 写死「月浸靛青」与文档矛盾——原型工件问题，与代码无关，已关闭。**2026-10-19：备选主题「月浸靛青」已正式落码**为用户可选的主色调变体（§2.0），默认仍为灯下誊写。

原型遗留工件问题（不影响代码）：三级灰 `--ink3 #787E88` 对 surface 仅 3.96:1 低于 AA，**代码侧已用提亮档 `nightFaint #8B929E` 落实**；jade/red/slate 的 dim/line token 与月浸靛青换肤不完整仍是原型工件自身的待修项。

### 7.5 裁决记录

**2026-10-14（用户）**

- **青瓷保留**（「按照原型来做」）：jade `#8FBBA9` = 监听/确认/成功；亮色文本档 jadeDeep `#477462`（对 paper 4.6:1）。
- **琥珀 = 录制 + 主动**：取代「红橙只属录音中」旧条款；亮色文本档 recordingInk `#8A5F26`、slateInk `#626C7D`、dangerInk `#945151`（全部对 paper ≥4.5:1，WCAG 实测）。
- **两套品牌字体引入**：NotoSerifSC + JetBrainsMono（pubspec fonts 注册，`EchoFonts` 为唯一定义处）。
- **说话人五色**：属品牌色定义，集中在 `EchoColors.speakerPalette`（§6 第 6 条的「唯一定义处」规则不豁免、以集中定义满足）。
- **判定口径（产品层随裁决落码）**：任务意义判定发大模型且每段自动（只发文字）——归置页副标题、隐私流向图、首启文案均已按此口径（privacyFlowLocalDesc 止于「区分说话人」，privacyFlowWhenSummary =「判定每段自动 · 总结在你点击时」）。

**2026-10-16（用户）**

- **「回响 · 极光」皮肤移除**（用户反馈「第一次的模型引导和下载和原型的样式不一样」）：首启引导页与「设置 → 本机语音模型」页按原型回归「灯下誊写」标准主题（整页跟随系统亮暗）；`aurora.dart`（Aurora token、AuroraBackground / AuroraRing / AuroraText / AuroraButton）与旧逐文件清单全部删除，下载进度改用 5px 聚合进度条，品牌色唯一定义处回到 `theme.dart` 的 `EchoColors`（组件语言见 §4.5）。同日稍后另新增行式「下载内容」清单展示逐文件状态（见 §4.5），是新组件而非 Aurora 回潮。
- **HUD 整窗可拖**（推翻同日去边框时「不可拖动（用户拍板接受）」的旧取舍）：用户明确要求去边框小窗整窗可拖；pan 手势 + FFI `performWindowDragWithEvent:` 派发 AppKit 主线程的实现与手势竞技场语义见 §4.2.1。

**2026-11-09（用户）**

- **HUD 小窗换 desktop_multi_window 重做**（推翻 windowing 轨道的「不能置顶 / 无透明窗口」两条被迫取舍）：窗口无边框 + 背景透明 + 置顶（floating）+ 全屏可见；实现走原生回调配样式（见 §4.2.1 与 CONTRIBUTING「多窗口备注」），仓库整体回 stable 模板壳，windowing 构建轨道拆除。透明根因（`FlutterViewController.backgroundColor` 默认黑）与拖动手法（手势 → startDrag 通道 → `performDrag`，弃 `isMovableByWindowBackground` 的原因）见 §4.2.1。
