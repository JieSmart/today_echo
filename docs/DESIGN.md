# Design — 今日回响（shadcn 中性）

本文从已落地代码反推本应用的视觉设计系统，所有 token 与规则均可在代码中找到出处。视觉基调是 **shadcn 中性（zinc）**（2026-12-03 用户拍板，shadcn-restyle 轮）：`shadcn_ui 0.61.2` + `material_ui ^1.11.1` 底座，页面控件一律 `Shad*` 或应用侧 `Echo*`；**无蓝**，唯一彩色是 destructive 红（只给删除与错误）。旧视觉体系已整体退役（§9.2）。组件行为以 shadcn_ui 0.61.2 源码为准；本文定「用什么、什么参数、什么边界」。交互行为基准仍是 `docs/今日回响 产品设计原型/`，其视觉语言已作废，只取行为不取色（§9.1）。

> 落地位置：`apps/today_echo/lib/ui/theme/`（`echo_tokens.dart` / `echo_shad_theme.dart` / `echo_text_style.dart` / `echo_fonts.dart` / `echo_text_scale.dart`，`theme.dart` 为 barrel）、`lib/ui/widgets/`（共享组件）、`lib/ui/adaptive/`（导航壳）、`lib/ui/hud/`（HUD 内容）、`macos/Runner/MainFlutterWindow.swift`（HUD 原生窗口与玻璃）。

---

## 1. 设计理念

**三个气质关键词**：

1. **安静**——不打扰是产品原则（PRODUCT 原则 4）。界面大部分时间是背景：状态是一个点、一行字、一个形状，动效只解释机器在做什么；不靠颜色喊叫。
2. **可信**——数字等宽、进度真实、隐私去向画得出来；失败留在原地给下一步。用户要相信「它真的在听，也只在这台机器上」。
3. **克制**——颜色是证据不是装饰。整份界面只有一块墨（录音中的状态卡、品牌标记）是重的；其余靠间距、描边、字重分层。

**大胆只花在一处**：`ink` 墨块。录音状态卡与侧栏品牌标记共用同一块墨；除此之外没有第二个重色面。

**为什么适合这个产品**：全天录音工具的界面长期处于「背景存在」状态。中性实色表面让文字始终可读，状态信号（实心点 / 空心环 / 条纹 / 描边）在干净纸面上反而更醒目；Flutter 层没有桌面 backdrop 采样，主窗不做玻璃，唯一真玻璃留给 HUD 原生层（§5.11）。

**名字的意象**：「今日回响」——一天的声音在夜里回响成文字；这一意象由总结正文的衬线「誊写」质感与中性纸面承载，不做整页换肤。

**反套路自检**：不做主窗玻璃拟态、不做渐变、不做彩色数据可视化、不做大圆角卡片堆叠、不做装饰性图标墙。界面像一张干净的纸，状态像纸上的墨点。

---

## 2. 色彩系统

唯一定义处：`apps/today_echo/lib/ui/theme/echo_tokens.dart` 的 `EchoTokens`（`ShadColorScheme` 亮暗两套 + `custom` + 说话人灰阶 + 圆角 + 阴影）。页面与共享组件只经 `EchoTokens.of(context)` 取色；页面代码不出现裸 `Color(0x…)`（2026-12-03 清查：`lib/ui` 除 `echo_tokens.dart` 外零裸色值）。

### 2.1 主题接线（EchoShadTheme）

`apps/today_echo/lib/ui/theme/echo_shad_theme.dart` 的 `EchoShadTheme` 收口 `ShadThemeData`，亮暗各一个 `static final` 单例（避免重建触发主题插值）：

```dart
ShadThemeData(
  brightness: <light|dark>,
  colorScheme: EchoTokens.schemeOf(brightness), // ShadColorScheme
  radius: EchoRadii.baseRadius,                 // 6
  disabledOpacity: .5,
  textTheme: <EchoTextStyle 十三档映射>,
  // 组件槽位见下表
)
```

根壳：`lib/ui/app.dart` 的 `TodayEchoApp` 用 `ShadApp(theme: EchoShadTheme.light(), darkTheme: EchoShadTheme.dark(), themeMode: material_ui.ThemeMode.system)`；`ThemeMode` 由入口 / 测试传入。App 内不提供手动亮暗开关。HUD 子窗用 `lib/ui/hud/hud_shad_app.dart` 的 `HudShadApp`，亮暗两槽都喂暗色主题、`themeMode: dark`，永远暗色。

必须覆写的库默认值（否则出现蓝色 / 不合口径的尺寸）：

| 位置 | 库默认 | 本轮值 | 代码落点 |
|---|---|---|---|
| `colorScheme.selection` | 亮 `#B4D7FF` / 暗 `#355172`（蓝） | 亮 `#D4D4D8` / 暗 `#3F3F46` | `echo_tokens.dart` 显式构造 |
| `colorScheme.input` | 亮 `#E4E4E7` / 暗 `#27272A` | 亮 `#8B8B93` / 暗 `#71717A`（控件边界 3:1） | 同上 |
| `colorScheme.mutedForeground` | 亮 `#71717A`（压 muted 底 4.40:1） | 亮 `#6B6B73`（4.81:1） | 同上 |
| `colorScheme.destructive` / `destructiveForeground` | `#EF4444` / `#FAFAFA`（白字 3.6:1） | 亮 `#DC2626` / `#FAFAFA`；暗 `#F87171` / `#18181B` | 同上 |
| `cardTheme.shadows` | `ShadShadows.sm` | `const <BoxShadow>[]`（卡片不投影，层级靠描边） | `echo_shad_theme.dart` `cardTheme` |
| `inputTheme.style` | `muted`（14px） | 15 / 22 · 400，占位同尺寸 `mutedForeground` | `echo_shad_theme.dart` `inputTheme` |
| `switchTheme.uncheckedTrackColor` | `input` | `muted` + `EchoSwitch` 未选态 1px `input` 描边 | `echo_shad_theme.dart` + `echo_switch.dart` |

`ShadColorScheme.custom` 承载 5 个自定义 token（`ink` / `inkForeground` / `inkMuted` / `inkBorder` / `destructiveInk`），页面只经 `EchoTokens` 读取。

> `shadcn_ui` 依赖 `material_ui`。App 代码只在 3 个根壳（`app.dart`、`run_app.dart`、`hud_shad_app.dart`）与测试壳取 `ThemeMode`，**页面不 import Material 控件**。`gpt_markdown 1.4.1` 基于 `material_ui`，必须经 `EchoMarkdown` 显式接线（§5.12），否则落回 Material 默认紫/蓝。

### 2.2 颜色 token（具名、精确值）

`ShadColorScheme` 字段（全部定义于 `echo_tokens.dart` 的 `_light` / `_dark`）：

| Token | 亮色 | 暗色 | 用途 |
|---|---|---|---|
| `background` | `#FFFFFF` | `#09090B` | 页面底、输入框底、弹层内底 |
| `foreground` | `#09090B` | `#FAFAFA` | 正文、图标、主文字 |
| `card` | `#FFFFFF` | `#09090B` | 卡片 / 分组表面（靠 `border` 区分） |
| `cardForeground` | `#09090B` | `#FAFAFA` | 卡内文字 |
| `popover` | `#FFFFFF` | `#09090B` | 菜单、对话框、toast、dock |
| `popoverForeground` | `#09090B` | `#FAFAFA` | 弹层文字 |
| `primary` | `#18181B` | `#FAFAFA` | 反色主操作、选中、计数角标、录制胶囊 |
| `primaryForeground` | `#FAFAFA` | `#18181B` | 反色底上的文字 |
| `secondary` | `#F4F4F5` | `#27272A` | 次级按钮、已确认徽章、步骤完成态 |
| `secondaryForeground` | `#18181B` | `#FAFAFA` | 次级底上的文字 |
| `muted` | `#F4F4F5` | `#27272A` | 轨道、骨架、分段容器、悬停底 |
| `mutedForeground` | `#6B6B73` | `#A1A1AA` | 次要文字、占位、元数据 |
| `accent` | `#F4F4F5` | `#27272A` | 悬停底、选中行、导航选中 |
| `accentForeground` | `#18181B` | `#FAFAFA` | 悬停 / 选中底上的文字 |
| `border` | `#E4E4E7` | `#27272A` | 卡片、分隔线、装饰描边 |
| `input` | `#8B8B93` | `#71717A` | 表单控件边界（≥3:1） |
| `ring` | `#18181B` | `#D4D4D8` | 焦点环 |
| `destructive` | `#DC2626` | `#F87171` | 危险实心底（按钮 / 错误最小标签） |
| `destructiveForeground` | `#FAFAFA` | `#18181B` | 危险实心底上的文字 |
| `selection` | `#D4D4D8` | `#3F3F46` | 文本选中底（覆写库默认蓝） |

`custom` 扩展：

| Token | 亮色 | 暗色 | 用途 |
|---|---|---|---|
| `ink` | `#18181B` | `#18181B` | 录音状态卡、品牌标记（亮暗同值） |
| `inkForeground` | `#FAFAFA` | `#FAFAFA` | 墨块上的主文字 |
| `inkMuted` | `#A1A1AA` | `#A1A1AA` | 墨块上的次要文字 |
| `inkBorder` | `rgba(250,250,250,.12)`（`0x1FFAFAFA`） | 同左 | 墨块 / HUD 的 1px 描边 |
| `destructiveInk` | `#B91C1C` | `#FCA5A5` | 危险**文字**档（白底 6.47:1 / 夜底 10.5:1） |

说话人五级灰（`EchoTokens.speakerInkLight` / `speakerInkDark`，静态常量，不进 `custom`）：

| 序 | 亮色 | 暗色 |
|---|---|---|
| 1 | `#09090B` | `#FAFAFA` |
| 2 | `#27272A` | `#E4E4E7` |
| 3 | `#3F3F46` | `#D4D4D8` |
| 4 | `#52525B` | `#A1A1AA` |
| 5 | `#6B6B73` | `#8B8B93` |

全部 ≥4.5:1；不再用色相区分说话人。

### 2.3 圆角、边框、阴影与间距

`EchoRadii`（`echo_tokens.dart`）：

| 类别 | 值 | 用法 |
|---|---|---|
| `sm` | 4 | 菜单项、小标签内块、复选框 |
| `base` | 6 | 按钮、输入框、下拉触发、侧栏项、分段项 |
| `md` | 8 | 卡片、分组、对话框、popover、toast、设置弹窗 |
| `lg` | 12 | 移动端 sheet 顶部 |
| `dock` | 16 | 浮动 dock、HUD 内容块（与原生玻璃层同 16） |
| `full` | 9999 | 徽章、状态胶囊、进度、圆点、开关 |

`EchoShadows`（`echo_tokens.dart`；暗色换黑并提高 alpha）：

| 档 | 亮色值 | 暗色值 | 用法 |
|---|---|---|---|
| `sm` | `0 1px 2px 0 rgba(9,9,11,.06)` | 同形黑 `.5` | 分段选中块 |
| `md` | `0 4px 12px -2px rgba(9,9,11,.10), 0 1px 2px 0 rgba(9,9,11,.06)` | 同形黑 `.6` | 菜单、toast |
| `lg` | `0 16px 40px -8px rgba(9,9,11,.18), 0 2px 6px 0 rgba(9,9,11,.08)` | 同形黑 `.75` | 对话框、设置弹窗、dock |

- **描边**：卡片 / 分组用 1px `border`；表单控件用 1px `input`；焦点用 `ring`（输入框聚焦 2px，见 `inputTheme.decoration.focusedBorder`）。
- **卡片不投影**：`cardTheme.shadows` 显式空数组；层级靠空间、背景与描边。
- **间距刻度**：4 / 8 / 12 / 16 / 24 / 32（UI.md §2.3）。代码没有集中常量，按组件取值：页面 gutter 24/16、列表行 12/16、对话框 24、分组间距 24、页面区段 24–32；局部例外（录音状态卡内边距 20、dock 内边距 6）以组件节为准。规则：组内 8，组间 ≥16（至少 2×），页面区段 24–32，章节 56。

### 2.4 用色规则与对比度

1. **无蓝**：按钮、链接、焦点环、文本选中、进度填充、图标一律中性前景 / 灰色阶；`selection` 已从库默认蓝覆写为中性灰。
2. **唯一彩色 destructive 红**：只表达删除与失败；不标记录制、不做选中、不做强调、不做计数角标。危险文字用 `destructiveInk`，危险实心底用 `destructive`。
3. **状态靠形状 / 层级 / 文字**：录制 = 实心点 / 反色胶囊；监听 = 空心环；处理中 = 条纹；待确认 = 描边 + 空心方块；已确认 = `secondary` + 勾。每个状态同时有形状与文字，不靠颜色单独区分（WCAG 1.4.1）。
4. **亮暗配对取档**：`destructiveInk` 亮 `#B91C1C` / 暗 `#FCA5A5`；`destructive` 亮 `#DC2626` / 暗 `#F87171`；说话人灰阶按亮度取表；`ink` 系亮暗同值。
5. **整屏只有一块墨**：`ink` 只给录音状态卡与品牌标记；其余表面用 `background` / `card` / `muted`。
6. **不新造灰阶**：只用 §2.2 的阶梯；中间灰不够用时改语义，不新加第十二种灰。
7. **不使用成功 / 警告语义色扩展**：库的 success 绿 / warning 橙不进入界面；需要「好 / 需注意」时用中性图标 + 文案，危险才用红。
8. **裸色只许 token 定义处**：页面 / 共享组件不出现 `Color(0x…)`；自绘件的临时透明值走 `EchoTokens.transparent`。

对比度（WCAG AA：正文 4.5 / 控件边界 3；按亮暗 token 计算）：

| 场景 | 亮色 | 暗色 | 比值（亮 / 暗） |
|---|---|---|---|
| 正文 `foreground` / `background` | `#09090B` / `#FFFFFF` | `#FAFAFA` / `#09090B` | 19.9 / 19.1 |
| 次要文字 `mutedForeground` / `background` | `#6B6B73` / `#FFFFFF` | `#A1A1AA` / `#09090B` | 5.28 / 7.76 |
| 次要文字 / `muted` 底 | `#6B6B73` / `#F4F4F5` | `#A1A1AA` / `#27272A` | 4.81 / 5.81 |
| 主按钮文字 / `primary` | `#FAFAFA` / `#18181B` | `#18181B` / `#FAFAFA` | 17.0 / 17.0 |
| 危险文字 `destructiveInk` / 背景 | `#B91C1C` / `#FFFFFF` | `#FCA5A5` / `#09090B` | 6.47 / 10.5 |
| 危险实心 `destructiveForeground` / `destructive` | `#FAFAFA` / `#DC2626` | `#18181B` / `#F87171` | 4.63 / 6.40 |
| 输入边界 `input` / 背景（非文字 3:1） | `#8B8B93` / `#FFFFFF` | `#71717A` / `#09090B` | 3.38 / 4.12 |
| 焦点环 `ring` / 背景（非文字 3:1） | `#18181B` / `#FFFFFF` | `#D4D4D8` / `#09090B` | 17.7 / 13.5 |

---

## 3. 字体与文字层级

唯一定义处：`echo_fonts.dart` 的 `EchoFonts` 与 `echo_text_style.dart` 的 `EchoTextStyle`。字体资产在 `apps/today_echo/pubspec.yaml` 的 `fonts:` 注册；Geist 由 shadcn_ui 包内置（`packages/shadcn_ui/Geist`），无需新增资产。

### 3.1 三副面孔

| 角色 | 字体族 | 回退链 | 用在哪 |
|---|---|---|---|
| 无衬线 | `packages/shadcn_ui/Geist` | `PingFang SC` / `Noto Sans SC` / `Noto Sans CJK SC` | 界面、正文、按钮、列表、搜索片段标题 |
| 衬线 | `NotoSerifSC` | `Songti SC` / `serif` | 品牌名、页面大标题、今天日期头、周总结标题、日历月/年标题、总结 Markdown 正文 |
| 等宽 | `JetBrainsMono` | `SF Mono` / `Menlo` / `monospace` | 计时、时间戳、计数、剩余空间、进度字节、模型体积（始终 tabular figures） |

### 3.2 EchoTextStyle 十三档

`EchoTextStyle` 枚举（`echo_text_style.dart`，`letterSpacing: 0`，中文不设负字距）：

| # | Token | 字号 / 行高 | 字重 | 字体 | 主题槽位（`echo_shad_theme.dart`） | 典型用途 |
|---|---|---|---|---|---|---|
| 1 | `display` | 40 / 48 | 600 | 无衬线 | `h1Large` | 预留（当前无消费点） |
| 2 | `largeTitle` | 34 / 42 | 600 | 无衬线 | `h1` | 引导页大标题 |
| 3 | `title1` | 28 / 36 | 600 | 无衬线 | `h2` | 子页标题 |
| 4 | `pageTitle` | 24 / 32 | 600 | **衬线** | `h3` | 窄屏页面大标题、今天日期头 |
| 5 | `title2` | 22 / 30 | 600 | 无衬线 | `custom['title2']` | 区块标题 |
| 6 | `title3` | 20 / 28 | 600 | 无衬线 | `h4` | 卡片标题、模型档位名 |
| 7 | `headline` | 18 / 26 | 600 | 无衬线 | `large` | 强调行标题 |
| 8 | `body` | 16 / 26 | 400 | 无衬线 | `p` | 正文、行标题 |
| 9 | `callout` | 15 / 22 | 400 | 无衬线 | `custom['callout']` | 次要正文、说明 |
| 10 | `subheadline` | 14 / 20 | 500 | 无衬线 | `small` | 按钮标签、行尾值 |
| 11 | `footnote` | 13 / 18 | 400 | 无衬线 | `muted` | 元数据、帮助文字 |
| 12 | `caption1` | 12 / 16 | 400 | 无衬线 | `custom['caption1']` | 徽章外的小字、计数说明 |
| 13 | `caption2` | 11 / 15 | 500 | 无衬线 | `custom['caption2']` | 眉标、导航计数、10.5–11 的最小字 |

`EchoTextStyle.serif()` 与 `EchoTextStyle.mono()` 是两个显式角色：

- **衬线**：默认 15 / 22 · 600；页面大标题由 `pageTitle`（24 / 32）承载；品牌名 15 / 22 · 600（`echo_sidebar.dart`）；日历月/年标题 15 / 22 · 600（`calendar_panel.dart`）；总结页日期切换 20 / 28 · 600（`date_switcher.dart`）；周总结标题 22 / 30 · 600（`summary_page.dart`）；Markdown 正文 16 / 29 · 400（`echo_markdown.dart`）。
- **等宽**：`mono` 始终带 `FontFeature.tabularFigures()`；所有会变的数字（计时、时间戳、计数、剩余空间、进度字节、模型体积、日历数字、周打点计数、HUD 计时）必须走它。

规则：

- 正文最小 15；`caption1/2` 只做元数据，不承载唯一信息。
- 页面大标题只在窄屏（dock 形态）出现；桌面侧栏已高亮当前页，不再复述（沿用 2026-11-24 文案冗余审计）。
- 搜索片段标题按 D2 用无衬线 16 / 22 · 500（单行省略），不继承衬线（`search_page.dart`）。
- 导航标签是局部显式字号：侧栏项 13.5 / 20、dock 项 10.5 / 14，不占十三档。
- 主题 `ShadTextTheme.family` 设为 Geist；`h1Large/h1/h2/h3/h4/lead/large/small/muted` 逐项接 `EchoTextStyle`，`title2/callout/caption1/caption2` 进 `custom`。

---

## 4. 版式与布局

定义处：`lib/ui/widgets/page_layout.dart`、`lib/ui/adaptive/adaptive_scaffold.dart`、`echo_sidebar.dart`、`echo_dock.dart`、`app_view_scope.dart`、`echo_page_route.dart`。

### 4.1 断点与宽度

| 常量 | 值 | 含义 |
|---|---|---|
| `wideContentBreakpoint` / 840 | **840** | `< 840` 用 dock（窄屏）；`≥ 840` 用侧栏（宽屏） |
| 侧栏展开 / 收缩 | **220 / max(48, windowControls.width)**（macOS 70） | 250ms 过渡；侧栏固定、不玻璃 |
| 页面内容宽 | 今天 **720** / 搜索 **720** / 总结正文 **680** / 片段详情 **760** / 模型与引导 **720** / 上限 **1120** | 单列限宽居中；阅读行宽不膨胀 |
| 页 gutter | **24**（宽屏）/ **16**（窄屏） | `PageFrame` + `PagePadding` |
| 桌面默认窗口 | **1536 × 1050** | `MainFlutterWindow.swift` 的 `defaultContentSize` 与 `page_layout.dart` 镜像 |
| 设置弹窗 | **960 × 640**（左列 176；右栏内边距 24） | 小屏按可用空间收缩，水平 48 / 垂直 40 inset |
| HUD | **270 × 270** | 固定，不可缩放；文字固定 1.0 |

### 4.2 宽屏骨架（≥ 840）

- **左侧栏 `EchoSidebar`**（`echo_sidebar.dart`）：`card` 底 + 右 1px `border`。品牌区高 56：18px 墨块标记（`ink` 底 + `inkForeground` 波形图标，圆角 4）+ 衬线 15 · 600 产品名；宽度不足时只留居中标记。下方 **4 个 destination**（今天 / 归置 / 总结 / 搜索）：图标 16 + 标签 13.5，行高 36、圆角 6；选中 = `accent` 底 + `accentForeground` · 500。**设置按钮固定在左下角**（同款行样式，`margin-top:auto` 推到底部，不占 destination 计数，Key `sidebar-settings`）。计数角标 18 高、`primary` 反色（中性，不用红，≥10 显示 9+）。macOS 红绿灯占位 `Size(70, 28)`；侧栏是固定表面，不玻璃、不投影。
- **内容区单列**：即使宽屏也保持一列、限宽居中。
  - 今天页：页头（衬线日期 24 / 32 + 前后箭头 44 命中 + 状态胶囊 + 右端「总结今天」主按钮）→ 暂停横幅 → 过滤分段（全部 / 正事 / 待确认 / 最近删除 + 排序）→ 内联录音状态卡 → 时间线（LiveClip 置顶 + `ClipCard` 依次排）。内容 `maxWidth: 720`。
  - 总结页：日 / 周切换、日期切换、生成区；Markdown 正文限宽 680。
  - 搜索页：搜索框 → 「包含最近删除」行 → 建议 / 结果列表；内容 `maxWidth: 720`。
  - 片段详情：整页限宽 760。
  - 模型页 / 首启：内容 `maxWidth: 720`，`EchoScaffold` + 56 高 bar + 返回按钮。

### 4.3 窄屏骨架（< 840）

- 底部 **`EchoDock`**（`echo_dock.dart`）：5 项（今天 / 归置 / 总结 / 搜索 / 设置），项宽 62、项高 52、容器高 64（6 内边距）；`popover` 底 + 1px `border` + `shadow-lg` + 圆角 16；选中项 `accent` 底 + 圆角 12；图标 20 + 标签 10.5；宽 `min(400, 100% - 32)`；底部 12 + 安全区；正文底部避让 `EchoDock.insetOf(context)` = 64 + 16 + 安全区。
- 页面留白 16；窄屏整页可滚动（文字放大时不溢出）。
- Tab 切换写 `currentTabIndexProvider` + `IndexedStack`（保各 Tab 的 State）；**无 URL 路由**（不引 go_router）。

### 4.4 分组与排版规则（走查硬项）

1. **组间 ≥2× 组内**：组内间距 8；组与组之间 ≥16（常规 24）；页面区段 24–32。
2. **共享对齐边**：标题、正文、操作共享同一条左缘（页面 gutter / 列表行 padding），不出现只居中某一组。
3. **每屏一个主操作**：今天「总结今天」、总结「生成今日回响 / 生成本周回响」、首启「开始使用」；其余动作降级为 secondary / outline / ghost，不放 FAB。
4. **命中 ≥44**：视觉可以小，命中区用外层留白抬到 ≥44×44（日期箭头 44、状态卡开关 40 视觉 + 2 padding、步进按钮 32 视觉 + 6 padding、分段视觉 32 / 轨道 38 / 外层 44 命中带）。
5. **长文本换行 / 截断**：单行标题用 `maxLines: 1` + ellipsis；说明最多 2–3 行；窄屏与 textScaler 放大时优先省略而不是溢出。禁止用固定宽子级硬裁。

### 4.5 页面到达

`EchoPageRoute`（`echo_page_route.dart`）：200ms 淡入 + 8px 上移（`Curves.easeOutCubic`）；弹窗内跳子页先 pop 再 push。无卡片缩放转场。

---

## 5. 组件语言

导入约定：页面可 import `package:shadcn_ui/shadcn_ui.dart` 的标准控件；共享组件 import `../theme/theme.dart`（barrel）与 `Echo*`。页面**不得** import `package:flutter/material.dart`，不得使用 Material 页面组件。

### 5.1 按钮

`ShadButton` 按层级使用（主题尺寸与禁用态见 `echo_shad_theme.dart`）：

| 层级 | 组件 | 用途 | 关键参数 |
|---|---|---|---|
| 主操作（反色） | `ShadButton`（默认 primary） | 每屏至多一个：总结今天、生成今日回响、开始使用 | 高 40 / 内边距 16；`primary` 底；标签 14 · 500（`textTheme.small`） |
| 次级填充 | `ShadButton.secondary` | 行内区块动作：恢复 | `secondary` 底 |
| 描边 | `ShadButton.outline` | 表单次级：加载更多、去配置、回放、建议词 | 1px `input` 边框，底 `background` |
| 幽灵 | `ShadButton.ghost` | 弹窗取消、行尾动作、HUD「结束本段」 | 透明底，悬停 `accent` |
| 危险实心 | `ShadButton.destructive` | 只在确认弹窗的确认侧（彻底删除） | `destructive` 底 / `destructiveForeground` 字 |
| 危险文字 | `ShadButton.ghost` + 显式 `destructiveInk` | 行内删除入口「不是正事」「删除这段」 | 不铺红底 |

尺寸：`lg` 44 / 32、`regular` 40 / 16、`sm` 36 / 12、`icon` 40×40（`buttonSizesTheme`）。禁用只降不透明度（`disabledOpacity: .5`），保留文案，不换色。生成中：按钮内 14px `EchoSpinner` + 「生成中…」，不再叠第二个动作。

### 5.2 输入与搜索

- **文本输入 `ShadInput`**：高 ≥40，内边距 12 / 8，圆角 6，1px `input` 边框，文字 15 / 22 · 400，占位 `mutedForeground`；聚焦外圈 2px `ring`；错误态 1px `destructive` + 下方 `destructiveInk` 说明（`inputTheme`）。
- **搜索框**：整宽（搜索页 max 720），前置 16px search 图标，后置清除按钮；占位「搜索文字稿…」（沿用现有 l10n）；300ms 防抖行为不变（`search_page.dart`）。
- **设置项**：行标题 14 · 500 + 控件 + 一行 12.5 说明；开关与滑条必须有可见标签，`semanticLabel` 必填。
- **密码 / 密钥**：显隐切换保留，图标 Lucide（eye / eye-off），色走 `mutedForeground`。
- **控制器约束**：`ShadInput` 的 `initialValue` 与 `controller` 二选一（库断言）；本项目统一用 `TextEditingController`，由 State 持有、卸载时 dispose（`EchoDialog._InputDialogBody` / `InlineTextField`）。

### 5.3 开关、滑块、分段、选择、步进

| 控件 | 规格 | 代码落点 |
|---|---|---|
| 开关 | `EchoSwitch`（包 `ShadSwitch`）：44×24，拇指 20，圆角 full；开 = `primary` 轨道 + `background` 拇指；关 = `muted` 轨道 + 1px `input` 描边；外层 `Semantics(toggled:)` | `echo_switch.dart`、`echo_shad_theme.dart` |
| 滑块 | `ShadSlider` 库默认：轨道 8、拇指半径 10（直径 20）；已选区间 `primary`、未选区间 `secondary`、拇指 `background` + `primary` 环；片段详情按秒 `divisions` 吸附 | `segment_detail_page.dart`；主题未覆写 |
| 分段 | `EchoSegmented`（包 `ShadToggleGroup`）：容器 `muted`、圆角 8、内边距 3；视觉项高 32（轨道 38），选中 `card` 底 + 圆角 6 + `shadow-sm` + `foreground`；外层 44 命中带；标签 13 · 500，计数 11 等宽 | `echo_segmented.dart` |
| 下拉 / 选择 | `EchoPopupMenu`（包 `ShadPopover`）：触发高 40、1px `input`、值 14 · 500、尾部 chevron；菜单 4 内边距、项高 32、圆角 4、悬停 `accent`、选中尾部 check；菜单宽 160–320 | `echo_popup_menu.dart` |
| 步进器 | `EchoStepper` 自绘：高 32、1px `input`、按钮 32×32（+6 留白 = 44 命中）、值 13 等宽、最小宽 74 | `settings_widgets.dart` |

> `ShadPopover` 的 `controller` 与 `visible` 是 XOR（库断言）；`EchoPopupMenu` 只传内部 controller。`ShadSlider` 的 `initialValue` 与 `controller` 也是 XOR；片段详情用 `ShadSliderController(initialValue: 0)`。

### 5.4 徽章、状态胶囊与说话人

| 形态 | 组件 | 规格 |
|---|---|---|
| 语义状态徽章 | `EchoStatusChip`（状态语义唯一落点） | 最小高 24（+垂直留白，1.6 倍文字不裁切），内边距 10 / 2，圆角 full，12 / 16 · 500；前导形状：录制 7px 实心点、监听 7px 空心环、处理中三根条纹、待确认 7px 空心方块、已确认 check 12、暂停 pause 10、停止 stop 10、最近删除 / 失败 alert 11 |
| 状态胶囊 | `EchoStatusChip` 同一实现 | 今天页头 / 录音卡 / 归置共用；录制反色胶囊；监听 / 处理中 / 待确认 `input` 描边；暂停 / 停止 `border` 描边 + `mutedForeground`；删除 / 失败 10% `destructive` 淡底 + 35% 边框 + `destructiveInk` |
| 非状态标签 | `ShadBadge.outline` / `.secondary` | 设置里的中性标签；`ShadBadge.destructive` 库默认实心红，状态语义不直接用它 |
| 过滤 / 计数 | `EchoSegmented` + `EchoNavCountBadge` | 计数角标 18 高、`primary` 底 + `primaryForeground`、11 等宽、≥10 显示 9+ |
| 说话人标签 | 自绘 | 2px 竖条 + 「说话人 N」12.5 · 500；五级灰见 §2.2；时间轴色带同五级灰（55% 不透明） |

`StatusBadge` / `TriageBadge` 保留对外 API，内部统一走 `EchoStatusChip`。

### 5.5 卡片、列表行与片段卡

- **分组**：`card` 底 + 1px `border` + 圆角 8；组内行之间才用 1px 分隔线，组与组之间只留 ≥24 空间；卡片不投影。
- **标准行 `EchoListRow`**：高 ≥56，内边距 12 / 16；左图标 20 `mutedForeground`（可选）；标题 14 · 500 单行省略；说明 12.5 `mutedForeground`；尾部值 12 等宽 + chevron 16；整行可点（`EchoPressable`）。
- **今天页时间线**：保留**可展开 ClipCard 流**（不改为紧凑时间线行，见轮目录 UI.md §11「落地修订」）。LiveClip 永远置顶（`card` + `border`，实心点 + 等宽计时 + 28px 波形 + 最近 6 行实时字幕）；已存片段 `ClipCard` 依次排，排序只作用于已存片段。
- **片段卡 `ClipCard`**：`card` + 1px `border` + 圆角 8；头部 = 时间区间 12 等宽 + `TriageBadge` + chevron，标题 14 · 500，元信息 = 时长 12 等宽 + 就地播放按钮；展开态显示文字稿与说话人进度带（就地播放，`SpeakerTimeline`），操作行按状态给动作按钮（是正事 / 不是正事 / 回放 / 重新转写 / 反悔），危险动作只给 `destructiveInk` 文字色、不铺红底。
- **录音状态卡**：`ink` 底 + 圆角 8 + 内边距 20；暗色下加 `inkBorder` 1px，亮色无边框。状态行 8px 点（**常亮，不呼吸**；呼吸只在 HUD）+ 标题 15 · 600 `inkForeground` + 右置计时 24 等宽；波形白色；底部动作行左侧 40 视觉方形主开关（`inkForeground` 12% 底，+2 padding = 44 命中）+ 一行提示 13 `inkMuted`；录音中右侧「结束本段」ghost 文字按钮（`inkMuted` → 悬停 `inkForeground`）。整卡只有一个主开关 + 一个文字动作。
- **今天页页头**：衬线日期 24 / 32（可点开日历，44×44 命中）+ 前后箭头 + 状态胶囊 + 右端 `ShadButton`「总结今天 / 看当天总结」；日期只在「今天」时显示状态胶囊（历史日期隐藏）。
- **连续记录行**：仅今天且 N>0 时出现：flame 图标 + 13 `mutedForeground` 小字「连续记录 N 天」，数字 `EchoNumberText` 等宽；N=0 返回 `SizedBox.shrink()` 不空占位。
- **搜索结果卡**：`ShadCard` + `border`；头部片段标题无衬线 16 / 22 · 500（单行省略）+ 元信息 11 `caption2`（说话人数 / 时长 / 命中数等宽）；命中句行 = 等宽 11 时间戳 + 15 / 22 正文，命中词加粗 + `accent` 底；先展示 2 句，超出用 ghost「展开全部」。

### 5.6 对话框、菜单与轻提示

| 场景 | 规格 | 代码落点 |
|---|---|---|
| 确认对话框 | `EchoDialog.show` → `ShadDialog`：圆角 8，最大宽 512，内边距 24，`shadow-lg`，遮罩亮 45% / 暗 65%（`EchoTokens.barrierLight/Dark`）；标题 17 / 24 · 600，正文 13.5 `mutedForeground`；动作右对齐，主操作最后 | `echo_dialog.dart` |
| 危险确认 | `EchoDialog.show(destructive: true)` → `ShadDialog.alert`；确认侧 `ShadButton.destructive`，取消 `ghost`；标题写清后果 | 同上 |
| 菜单 / popover | `popover` 底 + 1px `border` + 圆角 8 + `shadow-md` + 4 内边距；项高 32、圆角 4、悬停 `accent`；选中 check 在尾部 | `echo_shad_theme.dart`、`echo_popup_menu.dart` |
| 轻提示 | `EchoBanner` → `ShadSonner`：顶部居中，`popover` 底 + 1px `border` + `shadow-md`，内边距 14 / 12，13.5 · 500；成功 = 中性 check，失败 = `destructiveInk` alert（不铺红底）；3s 自动消失 | `echo_banner.dart` |
| tooltip | `EchoTooltip` → `ShadTooltip`：`primary` 底 + `primaryForeground` 12 / 16，内边距 8 / 4，圆角 4；桌面悬停、触屏长按；键盘可达 | `echo_tooltip.dart` |
| 设置弹窗（macOS ≥840） | 960×640，圆角 8，`shadow-lg`；左列 176 分组导航（5 个类目标题下 12 组，两入口共用同一份清单；`muted` 底 + 右描边；选中项 `card` 底 + `shadow-sm`），右栏内容；底部关闭；不显示「设置」大标题，右栏不重复分组名 | `settings_dialog.dart` |
| 设置全页（Android / 窄屏） | 窄屏单列；宽屏时每个类目内左右两列（中缝 32），隐私分组通栏；「已保存」用中性 toast | `settings_page.dart` |

### 5.7 进度、加载与骨架

| 场景 | 规格 |
|---|---|
| 确定进度 | `ShadProgress` 主题高 8（细档 4），`muted` 轨道，`primary` 填充，圆角 full；数字在条外、等宽、12 |
| 不确定进度 | `ShadProgress(value: null)` 扫光；只在没有总量的场景（生成、清理） |
| 最近删除倒计时 | 高 4、`destructiveInk` 填充、`muted` 轨道、宽 220 |
| 骨架 | `EchoSkeleton`：`muted` 块、默认 12 高、圆角 4、1.6s 呼吸；列表行 = 28 圆 + 两行；首载优先骨架，不遮罩全页 |
| 行内加载 | `EchoSpinner`：14px、2px 环、一段透明；`semanticLabel` 必填；「减少动态效果」下静止 |
| 周打点 | 7 个 10px 圆：有日总结 = `primary` 实心，无 = 1px `input` 空心；标签 11 |
| 首启步骤 | 30 圆：已完成 = `secondary` + check；当前 = 2px `primary` 环 + 等宽数字；未来 = 1px `input`；连接线 1px `border` |

### 5.8 空态与引导

- `EchoEmptyState`：48 圆 `muted` 底 + 20px `mutedForeground` 图标；标题 15 · 600；说明 13 `mutedForeground`，最宽 340；**一个**出口（`secondary` 或 `outline` 小按钮）。
- 今天无录音：「这一天还没有录音 / 检查麦克风」；搜索无结果：「没有找到相关内容」+ 建议词；未配置模型：中性引导卡（`card` + `border`，16 内边距，图标 + 标题 14 · 600 + 说明 13 + `outline`「去配置」），不是错误横幅、不用红。
- 首启三步（隐私 / 授权 / 模型）页头 `_StepHeader`：30px 圆圈 + 步骤名 + 40px 发丝线；已完成 `secondary` + check、当前 `primary` 环、未来 `input` 描边；操作行左「上一步」+ 右主按钮「开始使用」；步骤切换 250ms。

### 5.9 导航与页面到达

| 形态 | 规格 |
|---|---|
| 桌面侧栏（≥840） | 宽 220 展开 / `max(48, windowControls.width)` 收缩（macOS 70），250ms；`card` 底 + 右 1px `border`；品牌区 56；4 个 destination（图标 16 + 标签 13.5，行高 36、圆角 6）；设置固定在左下角；选中 `accent`；计数角标中性反色 |
| 底部 dock（<840） | 5 项（今天 / 归置 / 总结 / 搜索 / 设置），项宽 62、项高 52、容器高 64；`popover` 底 + 1px `border` + `shadow-lg` + 圆角 16；选中 `accent` 底 + 圆角 12；图标 20 + 标签 10.5；宽 `min(400, 100% - 32)`；底部 12 + 安全区 |
| 页面切换 | 5 个 Tab：今天 / 归置 / 总结 / 搜索 / 设置；`currentTabIndexProvider` 不变；无 URL 路由 |
| 页面到达 | `EchoPageRoute`：200ms 淡入 + 8px 上移；弹窗内跳子页先 pop 再 push |

### 5.10 设置形态

- **桌面弹窗（macOS ≥840）**：`showShadDialog` 承载遮罩与弹层路由，本体自绘中性表面（`popover` 底 + 1px `border` + 圆角 8 + `shadow-lg`），960×640，水平 48 / 垂直 40 inset；左列 176 分组导航（`muted` 底 + 右描边，选中 `card` + `shadow-sm`），右栏 24 内边距；5 个类目标题下 12 个分组（录音 / 总结 / 术语表 / 大模型 / 远程转写 / 飞书 / 存储 / 本机语音模型 / 外观 / 语言 / 隐私 / 关于）；底部关闭。**不用 512 宽的 `EchoDialog`**（整块双栏面板）。
- **全屏页（Android / 窄屏）**：`SafeArea` + `PageFrame`；窄屏单列，宽屏每个类目内左右两列（中缝 32），隐私分组通栏（流向图要整行宽）。
- **外观分组只剩「文字大小」**（Key `text-size`）：五档 跟随系统（null）/ 0.85 / 1.0 / 1.25 / 1.5，写 `UiPrefsService` 的 `config/ui_prefs.json`；旧 `glass` 键读取时忽略、下次写入只写 `textScale` 自然丢弃，不阻断启动。旧版外观档位已删除（D1）。
- 分组行语言：`SettingsSection`（组外标题 + 描边块）+ `SettingsRow`（左标题右控件）；开关用 `EchoSwitch`；飞书接收目标 / 供应商选择用 `EchoPopupMenu`；密钥输入带显隐切换；供应商协议用 `EchoSegmented`；存储路径行含确认 / 进度 / 失败提示。

### 5.11 HUD 小窗（唯一玻璃）

窗口机制一律不动（AGENTS.md 红线）：一次创建 + show/hide 复用、`startDrag → performDrag`、透明窗三处 clear、置顶、全屏可见、整窗可拖、点按本体不恢复主窗；停止监听时整窗隐藏（HUD 不显示「已停止」）。原生侧：`MainFlutterWindow.swift` 的 `hudContentSize = NSSize(width: 270, height: 270)`。

- **唯一玻璃是原生层**：`NSVisualEffectView`（`blendingMode = .behindWindow`、`material = .hudWindow`、`state = .active`、圆角 16、`masksToBounds`）垫在 Flutter view 下方，由系统实时采样窗口背后内容并模糊调色；窗口 `appearance = darkAqua`，材质永远暗色。
- **Flutter 内容层**：`background` 74% 纱 + `inkBorder` 1px + 圆角 16（与原生玻璃一致，避免四角露出玻璃条）；不用 `Scaffold` / Material 底，根路由透明。
- **固定 1.0**：`HudShadApp` 用 `EchoTextScale.withNoTextScaling`，忽略应用级「文字大小」与系统 textScaler；270×270 内按 1.0 验收不溢出。
- **结构**：状态行（7px 点 + 状态文字 13 · 600 + 录音中才显示的 21px 等宽计时 + 最右 13px pin 开关，28 命中区；每次开始监听自动回到置顶）→ 26px 电平波形 → 滚动实时字幕（贴底跟随，上滚暂停、回底恢复；partial `inkForeground` + 光标，定稿 `inkMuted`，12 / 1.5；空流显示占位；暂停时优先显示暂停原因）→ 底部「结束本段」（仅录音中，左，`inkMuted` 12）+「打开主窗口」（右，`inkMuted` 12）。
- 状态覆盖「监听中 / 录音中 / 已暂停」；停止时窗口隐藏。**不放「停止监听」**。
- 呼吸：仅 HUD 录制点，1.8s opacity 1 ↔ .35；状态卡的点常亮；「减少动态效果」下不呼吸。

### 5.12 Markdown（gpt_markdown 1.4.1）

`lib/ui/widgets/echo_markdown.dart` 的 `EchoMarkdown` 是唯一入口：

- `GptMarkdownTheme` 映射标题（h1–h6 衬线）、`highlightColor` = `muted`、链接 `foreground` 下划线、代码块 `muted` 底 + 1px `border` + 等宽 13、引用左边 2px `border`、表格 1px `border`、checkbox `primary` 选中。
- `GptMarkdownThemeData` **没有正文槽位**；正文基准样式经 `GptMarkdown(style: bodyStyle)` 传入：衬线 16 / 29 · 400。
- alert 全中性（`mutedForeground` / `muted` 淡底），唯一 `caution` 用 `destructiveInk`；不出现库默认 tip 绿 / warning 橙。
- 限宽 680 居中；明暗各验一次，不落 Material 默认紫/蓝。

### 5.13 图标

- **图标单轨**：`lucide_icons_flutter ^3.1.25`；语义常量集中在 `echo_icons.dart` 的 `EchoIcons`（pin / sort / check / search / picker / caretDown / chevronBack / close / alert / pause / stop / record / eye / eyeOff / info），统一 `EchoIcon` 默认 16、颜色继承 `IconTheme` 或显式传入。不再有第二套图标轨。
- **应用图标**：`apps/today_echo/tool/gen_icons.py` 生成（4 倍超采样，不手改单张 PNG）。概念 = 墨黑圆角方块 + 居中五根纸白声纹：底 `#1C1B18`（`INK_BLOCK`），声纹 `#F1EEE8`（`WAVE_RGB`，旧蓝已退役）；macOS 圆角约 22.5% 边长 + 透明四角（16–1024 全套），Android 全出血方形（48–192 五密度）。修改设计重跑脚本生成全套。

### 5.14 保留自绘

| 自绘件 | 规格 |
|---|---|
| 日历面板 | 选中 = `primary` 实心 + `primaryForeground`；今天 = 1px `ring` 环；有录音的日子数字下 3px `foreground` 点（选中日不显示）；未来日期 `opacity .4` 禁用；月/年标题 Noto Serif SC 15 / 22 · 600；数字 14 等宽；格子高 44 |
| 实时波形 | 48 柱，柱宽 3、gap 3；录制 / 监听 = `foreground`（HUD 白），静默柱低不透明；无人声保持低基线 |
| 说话人时间轴 | 条带 14 高，命中区 40；五级灰（55% 不透明）铺在 `muted` 轨道；已播层 `foreground` 22%；播放头 2px `foreground` + 12px 圆形把手（`card` 底 + 1px `border`）；拖动预览松手才 seek；tooltip「拖动定位」；无图例 |
| 隐私流向图 | 三节点横排（3:4:3，箭头列 104）或纵向堆叠；节点 = `card` + `border` + 圆角 8；本机节点用 `primary` 实心小角标强调「不出第三方」；不用颜色区分节点 |
| `EchoStepper` | 见 §5.3 |

---

## 6. 状态矩阵（无蓝）

所有状态同时具备形状与文字，不靠颜色单独区分。下表颜色为 `EchoStatusChip` / `EchoStatusDot` 的实现值（`echo_status.dart`）。

| 状态 | 形状线索 | 亮色前景 / 背景 | 暗色前景 / 背景 | 徽章 / 组件 |
|---|---|---|---|---|
| **录制中** | 实心点（HUD 7px 呼吸 1.8s；状态卡 8px 常亮）+ 等宽计时 + 波形 | `primaryForeground` / `primary`（`#FAFAFA` / `#18181B`）；卡内 `inkForeground` / `ink`（`#FAFAFA` / `#18181B`） | `primaryForeground` / `primary`（`#18181B` / `#FAFAFA`）；卡内同墨块 | `EchoStatusChip(recording)` 反色胶囊；录音状态卡 `ink` 块 |
| **监听中** | 空心环 1.5px，不呼吸、不闪 | `mutedForeground` / `background`（`#6B6B73` / `#FFFFFF`），边框 `input` `#8B8B93` | `mutedForeground` / `background`（`#A1A1AA` / `#09090B`），边框 `input` `#71717A` | `EchoStatusChip(listening)` |
| **处理中** | 三根 2px 竖条（`EchoBusyIndicator`）依次起伏 | `foreground` / `background`（`#09090B` / `#FFFFFF`），边框 `input` | `foreground` / `background`（`#FAFAFA` / `#09090B`），边框 `input` | `EchoStatusChip(processing)` / `TriageBadge` |
| **待确认** | 描边 + 空心方块 7px | `foreground` / `background`，边框 `input` | 同构 | `EchoStatusChip(pending)`；计数角标 `primary` 中性反色（不是红） |
| **已确认** | 实心浅灰底 + 勾 12 | `secondaryForeground` / `secondary`（`#18181B` / `#F4F4F5`） | `secondaryForeground` / `secondary`（`#FAFAFA` / `#27272A`） | `EchoStatusChip(confirmed)` / `TriageBadge` |
| **已暂停** | 描边 + 暂停竖条，静止不呼吸 | `mutedForeground` / `background`，边框 `border` | 同构 | `EchoStatusChip(paused)`；原因用 `mutedForeground` |
| **已停止（未监听）** | 描边 + 空心方块 + 实心方块，静止 | `mutedForeground` / `background`，边框 `border` | 同构 | `EchoStatusChip(stopped)`；主操作「开始监听」 |
| **最近删除** | 红 + 倒计时（N 天） | `destructiveInk` / `destructive` 10% 淡底（`#B91C1C` / `#DC2626` 10%），边框 35% | `destructiveInk` / `destructive` 10% 淡底（`#FCA5A5` / `#F87171` 10%），边框 35% | `EchoStatusChip(trashed)`；倒计时条高 4 |
| **失败** | 红 + alert 图标，留在原地可重试 | `destructiveInk` / `destructive` 10% 淡底（`#B91C1C` / `#DC2626` 10%），边框 35% | `destructiveInk` / `destructive` 10% 淡底（`#FCA5A5` / `#F87171` 10%），边框 35% | `EchoStatusChip(failed)`；「重试」ghost + `destructiveInk` |

补充：

- **暂停原因**（磁盘 / 权限 / 模型 / 音频中断）只把「需要处理」的说明文字用 `destructiveInk`，不整块铺红；横幅本身是中性卡 + 描边 + 一个出口按钮。
- **失败重试入口**：ghost + `destructiveInk` 文字按钮「重试」，与错误说明同一行下方。
- **状态卡与 HUD 的一致性**：今天页状态胶囊、录音状态卡、HUD 状态点共用 `EchoStatusDot` / `EchoStatusChip` 的形状语言；三处对「录音 / 监听 / 暂停 / 停止」的形状与文字一致，不出现「胶囊是彩色、状态卡是灰点」的分叉。

---

## 7. 无障碍与验收要点

- **应用级文字大小**：`EchoTextScale` 的 `factor = (应用档位 ?? platformDispatcher.textScaleFactor).clamp(0.85, 1.6)`，用 `MediaQuery.copyWith(textScaler: TextScaler.linear(factor))` **替换**系统 scaler（应用档位是替代不是相乘）；只读 `platformDispatcher`，不读继承的 `MediaQuery`。设置五档见 §5.10。
- **最坏组合**：应用最大档 1.5 × 系统 2.0（应用档位优先，实际渲染 1.5；应用为 null 时系统 2.0 钳到 1.6）必须所有主页面、设置弹窗、模型页、引导页不溢出。测试口径：`tester.platformDispatcher.textScaleFactorTestValue = 2.0`（外层包 MediaQuery textScaler 是假绿）。
- **HUD 固定 1.0**：`MediaQuery.withNoTextScaling`，不接应用级与系统缩放；270×270 按 1.0 验收。BACKLOG 记「HUD 若未来要缩放，先解决固定窗与多行滚动字幕的溢出」。
- **对比度**：正文 AA ≥4.5；控件边界 / 焦点环 ≥3:1；次要文字压 `muted` 底也 ≥4.5（§2.4）。
- **焦点**：键盘焦点可见；输入框聚焦 2px `ring`；按钮 / 分段 / 导航项走库默认 focus 装饰，走查用键盘逐项验证。
- **命中区**：可点击 / 可触摸目标 ≥44×44；视觉可小，外层留白补齐（步进 32 + 6、状态卡开关 40 + 2、分段 32 / 轨道 38 + 44 命中带、日期箭头 44）。
- **语义**：`EchoSwitch` 带 `toggled` + 可见标签（`semanticLabel` 由调用方给）；`EchoSpinner` 的 `semanticLabel` 必填；`EchoSkeleton` 在有意义的首载占位处传 `semanticLabel`；导航项 `Semantics(selected:)`；状态胶囊 / 状态点带状态文字；日期与图标按钮带 tooltip。
- **减少动态效果**：呼吸点静止、骨架静止、条纹静止、spinner 静止；HUD 呼吸点不启动属预期。

---

## 8. 反例清单（明确不要做）

1. **任何蓝色**：按钮、链接、焦点环、文本选中、进度填充、图标。`ShadColorScheme.selection` 库默认是蓝，必须用主题覆写为中性灰。
2. **旧青系状态色、琥珀、绿、橙**：这些旧状态色全部退役；库默认 success 绿 / warning 橙也不许出现。
3. **红色用于非删除 / 非错误**：不标记录制、不做选中、不做强调、不做计数角标。
4. **只靠颜色区分状态**：每个状态必须同时有形状与文字（WCAG 1.4.1）。
5. **渐变、彩色阴影、主窗玻璃**：固定表面不玻璃、不投影；唯一玻璃与模糊在 HUD 原生层。
6. **Material 页面组件与 Material 默认色**：页面不 import `material.dart`；gpt_markdown 必须显式接线，不能落回紫/蓝回落主题。
7. **悬浮按钮（FAB）**：主操作固定在页头、卡内或稳定底栏。
8. **裸色值**：页面不出现 `Color(0x…)` 或随手 hex；只走 `EchoTokens` / 组件主题。
9. **比例字宽的数字**：所有会变的数字必须 mono + tabular。
10. **低对比文字承载关键信息**：次要文字压 muted 底也 ≥4.5；禁用态不承载唯一信息。
11. **随手新造灰阶**：只用 §2.2 的阶梯；中间灰不够用时改语义，不新加第十二种灰。
12. **用阴影叠层级**：层级靠空间、背景与描边；阴影只给浮层（菜单、toast、对话框、dock）。
13. **扫描线 / 彩色数据可视化 / 装饰性图标墙 / 大圆角卡片堆叠**：不属于这个产品。

---

## 9. 交互基准与裁决记录

### 9.1 原型交互基准（`docs/今日回响 产品设计原型/`）

2026-10-14 新增的可交互 HTML 原型（React + Babel，无构建依赖，浏览器直接打开 `index.html`），实现新功能界面时以它为**交互行为**基准：双端外壳（macOS 菜单栏 + 常驻侧栏、Android 底部导航）、五页面（今天 / 归置 / 搜索 / 总结 / 设置）、四个演练场景（常规 / 降噪未就绪 / 磁盘空间不足 / 无可总结片段）、首启引导三步。**该原型的视觉语言（两套旧主题，以及此后的旧视觉体系）均已作废，只取行为不取色**；视觉以本文为准，组件行为以 shadcn_ui 0.61.2 源码为准。

### 9.2 裁决记录

| 日期 | 结论 | 现状 |
|---|---|---|
| 2026-10-14 | 青瓷 `#8FBBA9` = 监听 / 确认 / 成功，亮色文本档 `jadeDeep #477462` | **已被 2026-12-03 取代**：青瓷退役，监听 = 空心环、确认 = `secondary` + 勾 |
| 2026-10-14 | 蓝 = 录制 + 主动操作（2026-11-24 主色由琥珀换标准蓝 `#3B82F6`） | **已被 2026-12-03 取代**：蓝色全部移除，录制 = `primary` 反色 + 实心点 |
| 2026-10-14 | 引入 NotoSerifSC + JetBrainsMono 两套品牌字体 | 保留；衬线只用于品牌 / 页标题 / 日期 / 总结正文，数字等宽 tabular |
| 2026-10-14 | 说话人五色属品牌色定义 | **已被 2026-12-03 取代**：说话人五级中性灰 |
| 2026-10-16 | 移除「回响 · 极光」皮肤；HUD 整窗可拖 | 保留；HUD 拖动走 startDrag → performDrag |
| 2026-11-09 | HUD 换 desktop_multi_window 独立子窗；一次创建 + show/hide 复用；点按本体不恢复主窗 | 保留；窗口机制不动 |
| 2026-11-23 | Prism 迁移：浮动玻璃 dock、玻璃双端默认 standard、旧双主题全删、新增「文字大小」 | **玻璃部分已被 2026-12-03 取代**（主窗无玻璃、无玻璃设置）；「文字大小」保留五档 0.85–1.6 |
| 2026-11-25 | HUD 小窗原生 `NSVisualEffectView` 真玻璃 | **保留**：唯一玻璃；270×270、透明窗、置顶、拖动不变 |
| 2026-12-03 | 改用 `shadcn_ui 0.61.2` + `material_ui ^1.11.1`，`gpt_markdown ^1.4.1`；移除 `prism_ui` | 落地；页面无 Material 控件，`material_ui` 仅 3 处根壳取 `ThemeMode` |
| 2026-12-03 | 纯 shadcn 中性（zinc），**无蓝**；唯一彩色 destructive 红；青瓷 / 青灰 / 绿 / 橙退役；说话人五级中性灰 | 落地；状态靠形状 / 层级 / 文字 |
| 2026-12-03 | HUD 保留原生毛玻璃 + shadcn 内容；270×270、窗口机制不动；文字固定 1.0 | 落地（D3） |
| 2026-12-03 | 字体：UI 无衬线（Geist + CJK 回退）、品牌 / 页标题 / 日期衬线、数字 JetBrainsMono tabular | 落地 |
| 2026-12-03 | 应用图标声纹由蓝改纸白（`#F1EEE8`），重生成全套 | 落地（`tool/gen_icons.py`） |
| 2026-12-03 | 删除「玻璃档位」设置与 `glassModeProvider` / `GlassMode` / `liquidGlass` 驱动；旧 `glass` 键忽略、下次写入丢弃 | 落地（D1）；设置 → 外观只剩「文字大小」 |
| 2026-12-03 | 导航契约不变：840 断点；桌面 4 项 + 左下设置；窄屏 5 项；内容 720/1120 | 落地 |
| 2026-12-03 | 搜索片段标题无衬线 16 / 22 · 500；日历月/年标题保留衬线 15 / 22 · 600 | 落地（D2） |
| 2026-12-03 | 待确认计数角标改中性反色（`primary` 底），红色只给最近删除 / 失败 / 彻底删除 | 落地（D4） |
| 2026-12-03 | 产品行为、交互流程、数据 / 录音 / 转写 / 总结逻辑、托盘与窗口机制全部不改 | 落地；本轮只换 UI |
