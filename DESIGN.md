# Design — 今日回响

本文档从已落地代码反推本应用的视觉设计系统。所有 token 与规则均可在代码中找到出处；产品层面的视觉承诺以 [`PRODUCT.md`](PRODUCT.md) 的 Brand Commitments 为准。

---

## 1. 设计理念

- **安静**：界面平时近乎无彩——暖纸灰或深夜蓝黑底上只有墨色文字与发丝线，App 常驻后台但不抢注意力（`apps/today_echo/lib/ui/theme/theme.dart` 文件头注释）。
- **纸感**：亮色主题是暖纸灰 `#F1EEE8`，像一本纸上的日记；界面语言是「描边块 + 行式列表 + 留白」，不是 Material 默认的投影卡片（PRODUCT.md Brand Commitments）。
- **状态即颜色**：颜色是状态信号而不是装饰。红橙 `#C9412E` 出现，就代表「正在录音」；靛紫 `#5B5BD6` 出现，就代表「这里可以交互/已被选中」。
- **名字的意象**：「今日回响」——一天的声音在夜里回响成文字；模型页保留深夜底「回响光环」作为这一意象的具象表达（`apps/today_echo/lib/ui/models/aurora.dart`）。

---

## 2. 色彩系统

唯一定义处：`apps/today_echo/lib/ui/theme/theme.dart` 的 `EchoColors`。

### 2.1 品牌 / 状态色（亮暗通用）

| Token | 值 | 用途 |
|---|---|---|
| `EchoColors.seed`（靛紫） | `#5B5BD6` | 交互主色：选中态、链接、开关、搜索命中高亮。`ColorScheme.fromSeed` 的种子色。**只做交互态，不做装饰** |
| `EchoColors.recording`（红橙） | `#C9412E` | 录音中状态：录制点、波形、大号计时所在块的唯一强调。**界面里唯一的「正在发生」信号** |
| `EchoColors.error`（红） | `#B3261E` | 失败徽标与错误文字（如时间轴行的转写失败原因） |

### 2.2 亮色（暖纸灰）

| Token | 值 | 用途 |
|---|---|---|
| `EchoColors.paper` | `#F1EEE8` | 亮色底：`surface` / `scaffoldBackgroundColor` |
| `EchoColors.paperInk` | `#1C1B18` | 亮色正文墨色（`onSurface`）；**同时是录音状态卡「录音中」时的墨黑块底色** |
| `EchoColors.paperMuted` | `#6F6B63` | 亮色次要文字（`onSurfaceVariant`） |
| `EchoColors.paperHairline` | `#1A1C1B18`（10% 墨色） | 亮色发丝线（`outlineVariant` / divider） |

### 2.3 暗色（深夜蓝黑）

| Token | 值 | 用途 |
|---|---|---|
| `EchoColors.night` | `#14161A` | 暗色底：`surface` / `scaffoldBackgroundColor` |
| `EchoColors.nightInk` | `#E8E6E1` | 暗色正文（`onSurface`） |
| `EchoColors.nightMuted` | `#8A8F98` | 暗色次要文字（`onSurfaceVariant`） |
| `EchoColors.nightHairline` | `#14FFFFFF`（8% 白） | 暗色发丝线（`outlineVariant` / divider） |

### 2.4 卡片底色（`EchoTheme._build` 的 cardTheme）

| 场景 | 值 |
|---|---|
| 亮色 | `Colors.white` |
| 暗色 | `#1B1E24` |

### 2.5 「回响 · 极光」配色（模型下载页专属，`apps/today_echo/lib/ui/models/aurora.dart` 的 `Aurora`）

模型页整页换肤为更深的夜色 + 单色光环，不影响其余页面：

| Token | 值 | 用途 |
|---|---|---|
| `Aurora.night` | `#0B0A1A` | 极光页底色 |
| `Aurora.violetGlow` | `#3B1F8F` | 左上角径向辉光 |
| `Aurora.tealGlow` | `#0E6E8C` | 右下角径向辉光 |
| `Aurora.ring` = `Aurora.violet` | `#8E7BFF` | **光环与进度数字的单一强调色，不做多色渐变，从头到尾一致** |
| `Aurora.ink` | `#F4F2FF` | 极光页正文 |
| `Aurora.muted` | `#CAC5EE` | 极光页次要文字 |
| `Aurora.faint` | `#9D98C4` | 极光页禁用态（TextButton disabled） |
| `Aurora.hairline` | `#14FFFFFF` | 极光页发丝线 |
| `Aurora.warn` | `#FFC46B` | 警告 |
| `Aurora.danger` | `#FF6B7D` | 危险 |

（`Aurora.cyan` `#4FD1E8` 已定义但当前仅作色板预留，未用于强调元素。）

### 2.6 用色规则

1. **红橙只属于「录音中」**：录制点、波形、录音计时块。监听中/暂停/停止一律回到 `onSurfaceVariant` 灰（`recording_status_card.dart` 的 phase→accent switch）。
2. **靛紫只做交互态**：选中、链接、开关、命中高亮、已转写徽标底（primaryContainer）。不做纯装饰。
3. **无绿色**：用户明确不喜欢，任何场景不引入绿色（PRODUCT.md）。
4. **无多色渐变**：光环、按钮、文字不用渐变；进度环从头到尾是单一紫色。背景辉光是单色径向淡出（`RadialGradient` 单色 → alpha 0），不算多色渐变。
5. 界面元素优先取 `ColorScheme` 语义角色（`surface` / `onSurfaceVariant` / `outlineVariant` / `primaryContainer`…），不要硬编码 hex；硬编码 hex 只允许出现在 `EchoColors` / `Aurora` 两处定义里。

---

## 3. 版式与布局

定义处：`apps/today_echo/lib/ui/widgets/page_layout.dart` 与 `apps/today_echo/lib/ui/adaptive/adaptive_scaffold.dart`。

### 3.1 断点与宽度

| 常量 | 值 | 含义 |
|---|---|---|
| `wideContentBreakpoint` / `wideLayoutBreakpoint` | **840** | 进入宽屏版式的最小宽度（侧栏 + 多栏内容），两处断点刻意保持一致 |
| `maxContentWidth` | **1120** | 页面内容最大宽度；更宽的屏幕两侧留白，阅读行宽不膨胀（`PageFrame` 居中限宽） |
| `pageGutter` | 24（宽屏）/ 16（窄屏） | `PagePadding` 统一水平留白 |
| `desktopWindowContentWidth/Height` | 1024 × 700 | macOS 首次启动默认窗口内容尺寸 |

### 3.2 宽屏骨架（≥ 840）

- **常驻侧栏**：`AdaptiveScaffold` 左侧 216px 品牌侧栏（`surfaceContainerLow` 底），顶部是品牌区（`audioWaveform` 图标 22 + 产品名 w600），下方 `NavigationRail`（`labelType: all`、`useIndicator: true`、透明背景），右侧 1px `VerticalDivider` 分隔。侧栏是常驻主导航，不是手机的旋转。
- **内容区双栏**：页面内部用「左固定 380px + 32px 间距 + 右自适应」的模式——
  - 今日页：左 = 录音状态卡 + 日期切换，右 = 时间轴（`today_page.dart`）；
  - 搜索页：左 = 搜索框，右 = 结果列表（`search_page.dart`）；
  - 设置页：两组分栏，左右各一个 `Expanded`，中缝 32px（`settings_page.dart` 的 `_SettingsColumns`）。
- **阅读行宽**：Markdown 正文限制 680px 居中（`summary_page.dart`）；片段详情整页限宽 760px（`segment_detail_page.dart`）。

### 3.3 窄屏骨架（< 840）

- 底部 `NavigationBar`（今日 / 总结 / 搜索 / 设置），单栏上下排。
- 页面留白 16；窄屏整体可滚动（文字放大 200% 时状态栏与时间轴一起滚动不溢出，`today_page.dart` 注释）。

### 3.4 等宽数字（tabular figures）

所有会随时间/数值变化的数字一律加 `FontFeature.tabularFigures()`，避免跳动：

- 时间轴行的时钟列（固定 56px 宽列 + tabular figures，`today_page.dart` `_TimelineTile`）；
- 录音中的大号计时（`headlineSmall` + tabular figures，`recording_status_card.dart`）；
- 设置页所有 trailing 数值（分钟数、时刻、保留天数、剩余空间，`settings_page.dart`）;
- 搜索结果的时间戳（`search_page.dart` `_ResultRow`）。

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
| 录音中 | **墨黑块** `EchoColors.paperInk`，无边框，radius 20 | **红橙** `#C9412E`，呼吸 | 标题白色 w600；右侧大号计时白色 `headlineSmall` + tabular figures；波形红橙；按钮底白 12% + 白图标 |
| 监听中 | 暖纸底 + 描边 | 暖灰常亮（`onSurfaceVariant`） | 波形用主色（靛紫） |
| 已暂停 | 暖纸底 + 描边 | `outlineVariant` | 显示暂停原因（`onSurfaceVariant`） |
| 已停止 | 暖纸底 + 描边 | `outlineVariant` | — |

波形（`live_waveform.dart`）：48 根 3px 宽、2px 间距的电平条，高 40；监听中靛紫、录音中红橙；无人声也保持 4% 低矮基线，让用户确认麦克风在工作。录音中还有「还有 N 段待处理 + 立即处理」的后处理行（白 70% / `onSurfaceVariant` + TextButton）。

### 4.3 行式列表

列表不用卡片，用「留白分隔 / 发丝线」：

- **今日时间轴**（`today_page.dart` `_TimelineTile`）：透明 `Material` + `InkWell`（radius 12），行内边距 `vertical: 14, horizontal: 4`，行与行之间只靠留白分隔，无卡片无分隔线。结构：56px 时钟列 → 时长（`bodyLarge` w600）+ 错误信息（`EchoColors.error`）→ `StatusBadge` → 18px `chevronRight`（`outline` 色）。
- **搜索结果**（`search_page.dart` `_ResultRow`）：行式 + 底部 1px `outlineVariant` 发丝分隔线；命中词**加粗 + 主色**（`_HighlightedText`）；下方 4px 间距的时间戳（`labelSmall` + tabular figures）。
- **转写句子列表**（`segment_detail_page.dart` `_TranscriptList`）：ListTile，当前播放句高亮为 `primaryContainer` 50% alpha（radius 12）；说话人标签用 container 色循环（`primaryContainer` → `secondaryContainer` → `tertiaryContainer` → `surfaceContainerHighest`，radius 6）。

### 4.4 状态徽标（`apps/today_echo/lib/ui/widgets/status_badge.dart`）

小圆角胶囊（radius 999，padding `h8 v2`，`labelSmall`），文字徽标为主：

| 状态 | 底 | 字 |
|---|---|---|
| 待处理 / 已降噪 | `surfaceContainerHighest` | `onSurfaceVariant` |
| 已转写 | `primaryContainer` | `onPrimaryContainer`（唯一带主色底的徽标） |
| 失败 | `EchoColors.error` 12% alpha | `EchoColors.error` |

### 4.5 光环组件（模型页专属，`aurora.dart`）

- `AuroraBackground`：深夜底 `#0B0A1A` + 两团单色径向辉光（左上紫 `#3B1F8F`、右下青 `#0E6E8C`，radius 1.1，淡出到 alpha 0）。
- `AuroraRing`：默认 320px；进度环线宽 = 宽度 × 0.072，圆头；实环之上叠一层同色 `MaskFilter.blur` 辉晕；轨道与内圈是 7–8% 白的细线；外圈 72 段虚线随 24s 慢转，暗示「声音在扩散」——**系统开启「减少动态效果」时不转**（`MediaQuery.maybeDisableAnimationsOf`）。
- `progress == null` 表示「检查中」，光环做无限慢转。
- `AuroraText`：光环中心的大号百分比数字，统一 `Aurora.ring` 单色，不用渐变填色。
- 光环是进度的唯一载体：粗环 + 柔光辉晕 + 大号百分比，单一强调色从头到尾一致。

### 4.6 按钮

| 层级 | 组件 | 场景 |
|---|---|---|
| 主要确认 | `FilledButton`（图标用 18px Lucide） | 空态「立即生成」、对话框「好」 |
| 次要操作 | `OutlinedButton.icon` | 重新生成、打开飞书链接、倍速切换 |
| 行内/弱操作 | `TextButton` | 「立即处理」、取消、复制链接 |
| 大开关 | `IconButton.filledTonal` | 录音状态卡的麦克风/停止按钮（录音中底改白 12%） |
| 播放 | `IconButton.filled` | 片段详情的播放/暂停 |
| 输入框 | `InputDecorationTheme(border: OutlineInputBorder())` | 全局统一描边输入框（`theme.dart`） |

### 4.7 其他全局约定

- AppBar：透明背景、`elevation: 0`、`scrolledUnderElevation: 0`、`surfaceTintColor` 透明、标题左对齐（`theme.dart`）。
- 空态：居中列 = 40px Lucide 图标（`scheme.outline` 色）+ 8/12px 间距 + `onSurfaceVariant` 文案 + （可选）行动按钮（`today_page.dart` / `summary_page.dart`）。
- 图标统一 Lucide（`lucide_icons_flutter`）；所有图标按钮带 `semanticLabel`/tooltip；对比度 ≥ AA；支持字号放大到 200% 不溢出（PRODUCT.md Accessibility）。

---

## 5. 两套主题：何时亮、何时暗

- **跟系统**：`MaterialApp` 同时注册 `theme: EchoTheme.light()` 与 `darkTheme: EchoTheme.dark()`，不指定 `themeMode`，默认 `ThemeMode.system`——亮暗完全跟随系统设置（`apps/today_echo/lib/ui/app.dart`），App 内不提供手动主题开关。
- **亮色（暖纸灰 `#F1EEE8`）**：白天线下开会、MacBook 常亮桌面的主场景。
- **暗色（深夜蓝黑 `#14161A`）**：晚上回看「今天干了什么」的场景——产品定位就是「夜里回响成文字」，系统切暗色时 App 自然进入夜色。
- **例外**：
  - 模型下载 / 首次引导页整页使用「回响 · 极光」主题（`Aurora.theme` 包裹），无论系统亮暗都是深夜底 + 紫色光环（`aurora.dart`）；
  - 加载中 / 出错的过渡态 `MaterialApp` 只注册亮色主题（`app.dart`）。

---

## 6. 反例清单（明确不要做）

1. **不要绿色**——用户明确不喜欢，任何状态/图表/徽标都不引入绿色。
2. **不要双色/多色渐变**——进度环、按钮、文字都不用渐变；进度强调从头到尾单一紫色（PRODUCT.md；`aurora.dart` 的 `ring` 注释）。
3. **不要 Material 投影卡片**——AppBar 与 Card 的 elevation 一律 0；容器层级用「1px outlineVariant 描边 + 16–20px 圆角」表达，不用阴影。内容列表用行式 + 留白/发丝线，不用 `Card` 包每一行。
4. **不要 FAB**——导航只有宽屏侧栏与窄屏底栏，页面内不放悬浮按钮；主要动作用 FilledButton / IconButton.filledTonal 放在固定位置。
5. **不要把红橙/靛紫当装饰**——红橙只出现在录音中状态；靛紫只出现在交互选中态；其余界面保持近乎无彩。
6. **不要硬编码散落的 hex**——品牌色/状态色只允许在 `EchoColors`（`theme.dart`）与 `Aurora`（`aurora.dart`）定义，页面代码一律取 `ColorScheme` 语义角色。
7. **不要让数字跳动**——所有随时间变化的数字必须加 `FontFeature.tabularFigures()`（见 §3.4）。
