# TECH.md — shadcn-restyle 技术方案（模块边界、主题、批次）

- 日期：2026-12-03
- 代码基线：`/Users/jiesmart/CodeProjects/today_echo/.worktrees/wt_shadcn`，HEAD `d7c7e71`
- 依据：`TEAM.md`（身份卡）、`STACK.md`、`PRODUCT.md`、`UI.md`、`AUDIT.md`、`CONSISTENCY.md`、`PLAN.md`、`RESEARCH.md`
- 结论：**只换 UI 层**。`shadcn_ui 0.61.2` + `material_ui ^1.11.1` 替换 `prism_ui`；主题收口为 zinc 中性、无蓝；HUD 只换 Dart 内容，原生 `NSVisualEffectView`/透明窗/置顶/拖动不动；产品行为、数据、录音/转写/总结逻辑一律不改；单 worktree、不 commit。

---

## 0. 范围、红线与契约冻结

### 0.1 本轮做什么

1. 依赖：新增 `shadcn_ui ^0.61.2`、`material_ui ^1.11.1`，`gpt_markdown ^1.3.4 → ^1.4.1`；最终移除 `prism_ui`。
2. 主题：`ShadApp` 根 + `EchoShadTheme` + `EchoTokens` + `EchoTextStyle` + 应用级文字缩放；无蓝、唯一彩色 destructive 红；亮暗双主题；HUD 永远暗色。
3. 共享组件：应用侧补 shadcn_ui 没有的导航、Spinner、EmptyState、Pressable、ListRow、弹窗/Toast 等；页面只经 `Echo*` 与应用主题取视觉。
4. 页面：今天、总结、归置、搜索、片段详情、设置（全页/弹窗）、模型页、首启引导、HUD 内容全部迁移；保留现有 l10n、Key、交互与状态机。
5. 图标：`tool/gen_icons.py` 的蓝声纹改墨块 + 纸白声纹；重生成 macOS/Android 图标（执行授权见 §9）。
6. 测试：测试壳换根、主题/共享组件测试、页面测试跟随迁移、最终全量 `flutter test` 全绿。

### 0.2 红线（全部来自 TEAM.md / PRODUCT.md / AUDIT.md）

- 不碰 `packages/**` 业务逻辑、`third_party/**`、`macos/Runner/**` 原生代码与窗口机制；不改数据 schema、录音/VAD/转写/说话人分离/判定/总结/飞书/保留策略。
- 不引回 Material 页面组件；页面不出现裸 `Color(0x…)`；不出现蓝/青瓷/青灰/绿/橙；红色只给删除与错误。
- HUD：原生玻璃、透明窗三处清黑、一次创建 + show/hide、`startDrag → performDrag`、不开 `isMovableByWindowBackground`、270×270、置顶、全屏可见、点本体不恢复——全部不动，只换 Dart 内容。
- 导航契约：840 断点；桌面 4 destination + 左下设置；窄屏 dock 5；展开 220 / 收缩 `max(48, windowControls.width)`（macOS 实测 70）；250ms；设置弹窗 960×640。
- 不 commit、不 push；全部改动留在 `.worktrees/wt_shadcn`。
- 不在项目根写运行时产物；测试临时目录走系统临时目录。

### 0.3 契约冻结（跨批共享的公开 API/Key，不得改名或改语义）

| 契约 | 位置 | 消费方 |
|---|---|---|
| `SettingsGroupId` 全部枚举值、`settingsCategories`、`buildSettingsSection(...)`、`showSettingsDialog(context, {initialSection})` | `lib/ui/pages/settings/` | 批 0 壳层、批 A today/summary |
| `openSettingsEntry(context, {section})` | `lib/ui/pages/today/today_page.dart` | 批 A summary、批 0 壳层 |
| `ModelsPage`、`ModelSetupPanel` 公开构造 | `lib/ui/models/` | 批 A today、批 C settings |
| `CrashReportPromptHost(child)`、`ChangelogPromptHost(child)` | `lib/ui/widgets/` | 批 0 `app.dart` |
| `LiveHud(onRestoreMain, onStartDrag, onPinnedChanged)` | `lib/ui/hud/live_hud.dart` | 批 0 `hud_sub_app.dart` |
| `HudShadApp({child})` | 批 0 新增 | 批 C 清尾 |
| `Echo*` 共享组件构造与语义 | 批 0 新增 | 批 A/B/C |
| 测试 Key：`toggle-listening`、`card-finish-segment`、`hud-finish-segment`、`hud-restore`、`hud-pin-toggle`、`sidebar-settings`、`settings-dialog-content`、`settings-dialog-close`、`confirm-clip`、`reject-clip`、`unconfirm-clip`、`retranscribe-clip`、`recover-clip`、`purge-clip`、`search-field`、`search-include-trashed`、`summary-today`、`generate-now`、`generate-weekly`、`side-nav-badge-*`、`dock-badge-*` | 现有测试 | 全部批次 |

---

## 1. 模块边界与数据流

### 1.1 模块表

| 模块 | 目录/文件 | 输入 | 输出/对外接口 | 谁调用 | 批次 |
|---|---|---|---|---|---|
| 主题与 token | `lib/ui/theme/` | `UI.md` 色值/字号/圆角 | `EchoShadTheme.light()/dark()`、`EchoTokens`、`EchoTextStyle`、`EchoFonts`、`EchoTextScale`、`EchoShadows/Radii` | 全 UI | 0 |
| 共享组件 | `lib/ui/widgets/echo_*.dart` | 主题 + l10n + 回调 | `EchoPressable`、`EchoListRow`、`EchoDialog`、`EchoBanner`、`EchoSegmented`、`EchoPopupMenu`、`EchoSpinner`、`EchoBusyIndicator`、`EchoEmptyState`、`EchoSkeleton`、`EchoPageRoute`、`EchoScaffold/EchoAppBar`、`EchoIcons`、`EchoStatusDot/Chip`、`TriageBadge`/`StatusBadge`、`SpeakerTimeline`、`LiveWaveform`、`BlinkingCaret` | 页面、HUD、壳层 | 0 |
| 导航壳 | `lib/ui/adaptive/`、`lib/ui/app.dart` | `currentTabIndexProvider`、`viewSizeProvider`、l10n、计数 provider | `AdaptiveScaffold`、`EchoSidebar`、`EchoDock`、`EchoViewScope`、根 `TodayEchoApp` | `run_app.dart`/入口 | 0 |
| 页面：今天/总结 | `lib/ui/pages/today/`、`lib/ui/pages/summary/` | 录音、片段、总结、设置 provider | 页面 UI；`openSettingsEntry` | 壳层 IndexedStack | A |
| 页面：归置/搜索/详情 | `lib/ui/pages/sort/`、`search/`、`segment/` | 待确认/最近删除、检索、片段播放 provider | 页面 UI | 壳层 / 路由 | B |
| 页面：设置/模型/首启 | `lib/ui/pages/settings/`、`lib/ui/models/`、`onboarding/` | 设置、模型、权限 provider | 页面 UI；设置弹窗/分组 | 壳层 / 路由 | C |
| 提示与 HUD 内容 | `lib/ui/widgets/crash_report_prompt.dart`、`changelog_prompt.dart`、`lib/ui/hud/` | 崩溃/更新、HUD bridge 状态流 | 弹窗 UI、HUD 内容 | `app.dart`、HUD 子窗 | C |
| 组装根 | `lib/run_app.dart`、`lib/ui/app.dart`、`lib/ui/hud/hud_sub_app.dart` | ProviderScope、设置、视图尺寸 | `TodayEchoApp`、`StartupFailureApp`、`runHudSubApp` | `main.dart`/`main_demo.dart` | 0 |
| 测试壳 | `test/helpers.dart` | DemoBackend overrides | `pumpApp`、`pumpPage`、`pumpPageNoSettle` | 26 个测试文件（141 处调用） | 0（C 清尾收口） |
| 文档 | `docs/product/shadcn-restyle/TECH.md`；阶段 5 `WALKTHROUGH.md` | 本方案、走查结果 | 批次/风险/验收记录 | 总指挥/走查员/评审 | 全程 |

### 1.2 主窗数据流

```
装配层 AppBootstrap → ProviderScope(overrides)
  → TodayEchoApp(settingsProvider, uiTextScaleProvider, viewSizeProvider)
  → ShadApp(theme/darkTheme=EchoShadTheme, themeMode=material_ui.ThemeMode.system)
  → builder: EchoTextScale → LayoutBuilder(写 viewSizeProvider)
       → EchoViewScope(840 / windowControls 70)
  → AdaptiveScaffold(currentTabIndexProvider)
       → 桌面：EchoSidebar(4 destination + 左下设置 + 计数角标)
       → 窄屏：EchoDock(5 destination + 计数角标) + 底部避让
       → IndexedStack[TodayPage, SortPage, SummaryPage, SearchPage, SettingsPage]
  → 页面 watch 领域 provider（录音状态、片段、总结、检索、设置）
  → 用户动作调用 controller/repository；弹窗经 EchoDialog，轻提示经 EchoBanner
```

- 页面不直接访问数据库/文件；只经 Riverpod provider 与 echo_core 契约。
- 跨页只允许：`echo_core` 契约、provider、`openSettingsEntry`/`showSettingsDialog`/`SettingsGroupId`、`Echo*` 共享组件。禁止页面 import 另一页面私有 widget（现有 `summary → today.openSettingsEntry` 除外，同批 A）。
- 主题/共享组件不得 import 页面或 provider。

### 1.3 HUD 数据流

```
主窗 engine：RecorderController 状态/电平/实时转写
  → HudWindowKeeper（一次创建 + show/hide 复用）
  → HudWindowBridge 私有通道（status/level/transcript/theme；命令 finishSegment/restoreMain/setAlwaysOnTop）
  → HUD 子 engine：ProviderScope(recorderControllerProvider = bridge.remoteController)
  → HudShadApp（ShadApp 永远暗色、透明根、固定 1.0）
  → LiveHud（C 起纯 shadcn 内容；拖动/点按/置顶/滚动字幕行为不变）
```

- HUD 不依赖主壳、页面、设置 provider；只依赖 bridge 契约与共享主题/组件。
- HUD 根不铺不透明背景；透明由 `ShadApp.backgroundColor: transparent` + `opaque: false` 路由保证，原生层不动。

### 1.4 依赖方向

- `theme/` ← `widgets/echo_*` ← `pages/` / `adaptive/` / `hud/` ← `app.dart` / `run_app.dart`。
- 页面可以 import `package:shadcn_ui/shadcn_ui.dart` 的标准控件；**不得** import `package:flutter/material.dart`、不得使用 Material 页面组件。`material_ui` 只允许在根/测试壳取 `ThemeMode`（最终态），以及 `gpt_markdown` 的 Material 主题由 `ShadApp` 自动提供。
- 旧 `prism_ui` 与过渡桥已在 C 清尾删除；`lib/`、`test/` 对 `prism` 零引用（§6.3 机械检查）。

---

## 2. 依赖与选型

### 2.1 依赖表（以 `flutter pub get` 后根 `pubspec.lock` 为准）

| 包 | 版本 | 来源/职责 | 处置 | 理由 |
|---|---|---|---|---|
| `shadcn_ui` | `^0.61.2` | shadcn/ui 的 Flutter 移植；组件与主题骨架 | 新增 | 组件覆盖最全、社区最大；0.61.2 要求 Flutter ≥3.47，本机 3.50.1 满足 |
| `material_ui` | `^1.11.1` | shadcn_ui 0.60+ 底座；`ThemeMode` 类型 | 新增（直依赖） | 不新增它会被 transitive 隐藏；App 代码只用 `ThemeMode` 等类型，不用 Material 控件 |
| `gpt_markdown` | `^1.4.1` | 总结 Markdown 渲染 | 升级（`^1.3.4`） | 1.4.1 已改用 `material_ui`，与 `ShadApp` 同底座；1.3.4 基于 `flutter/material`，类型不互通，会落回 Material 默认紫/蓝 |
| `prism_ui` | git ref `6c47901` | 旧 UI 全部 | 最终移除 | 双主题体系并存会碎片化；迁移完成后页面/tests/依赖全清 |
| `lucide_icons_flutter` | `^3.1.25` | 单轨图标 | 保留 | shadcn_ui 已依赖 lucide；不再使用 Prism Glyphs |
| `flutter_riverpod` | `^3.4.3` | 状态 | 保留 | 不动装配 |
| 字体资产 NotoSerifSC / JetBrainsMono | 既有 | 衬线/等宽 | 保留 | 无新增字体资产；Geist 由 shadcn_ui 包内提供 |

### 2.2 选型理由（每项最多 2 个候选）

- **shadcn_ui 0.61.2 vs shadcn_flutter 0.0.55**：前者是 shadcn/ui 的一比一移植、组件/主题最稳定、月下载与社区更大；后者风格非标准、互操作包另立体系。选 `shadcn_ui`。代价：无 Sidebar/Dock/Spinner/Skeleton/EmptyState，应用侧自建（§3.5）。
- **gpt_markdown 1.4.1 vs 停留 1.3.4**：1.3.4 依赖 `flutter/material`，其 `ThemeData` 与 `material_ui` 的 `ThemeData` 是不同类型，在 `ShadApp` 下无法共用主题，只能落回 Material 默认紫/蓝；1.4.1 用 `material_ui`，与 `ShadApp` 的 `AnimatedTheme` 同源。选升级。代价：`GptMarkdownThemeData`/`GptMarkdown` API 有变化，批 A 重写 `_markdownHost`。
- **material_ui 直依赖 vs 只靠 transitive**：shadcn_ui 已带它，但根/测试壳需要 `ThemeMode` 类型；直依赖避免“隐式可用、升级即断”。版本跟随 shadcn_ui 的 `^1.11.1`，不手写具体 patch。
- **移除 prism_ui**：没有第二个 UI 体系可替换；保留只会让页面继续双取色。移除动作放在 C 清尾（§5.6），避免 36 个文件在迁移中途断编译。

### 2.3 Material 边界与本地化

- **ThemeMode 来自 material_ui**：根 `TodayEchoApp.themeMode`、`ShadApp.themeMode` 使用 `material_ui` 的 `ThemeMode`；页面不 import 它。
- **ShadApp 自动注入本地化**：`ShadApp` 在自定义 delegates 之后固定追加 `GlobalShadLocalizations.delegate` 与 `GlobalMaterialLocalizations.delegates`（`/tmp/shadcn_ui_0612/lib/src/app.dart:440-446`）。因此：
  - 只注册 `AppLocalizations.delegate`（过渡期再加 `AppUiLocalizations.delegate`）；不要再手写 `GlobalWidgetsLocalizations`/Material 委托。
  - `gpt_markdown 1.4.1` 的 `Theme.of` 能拿到 `ShadApp` 生成的 Material `ThemeData`（`app.dart:494-545`），不会落回无主题。
  - 页面仍不 import/使用 Material 控件；`material_ui` 只作底座。
- **gpt_markdown 例外**：`GptMarkdownTheme` 显式接标题/代码/链接/引用/表格/checkbox/alert；`GptMarkdownThemeData` 没有正文槽位，正文基准样式必须另经 `GptMarkdown(style:)` 传入（`gpt_markdown-1.4.1/lib/theme.dart:24-40`、`lib/gpt_markdown.dart:124`）。明暗各验一次，防紫/蓝回落。
- `flutter: uses-material-design: true` **保留**：gpt_markdown 的 alert/checkbox 等内部使用 Material 图标字体；删掉会出现缺字形。

### 2.4 过渡期 API 兼容（保 `dart analyze` 全绿）

- 批 0 起 `TodayEchoApp.themeMode` 与 `pumpPage(themeMode:)` 仍收 `prism.ThemeMode`，内部映射到 `material_ui.ThemeMode`；C 清尾改为 `material_ui.ThemeMode` 并同步 4 处测试引用（`app_shell_test`、`summary_page_test`、`speaker_timeline_test`、`helpers`）。这样 26 个测试文件、141 处调用不必在批 0 全改。
- `prism_ui` 依赖与 `legacy_prism_theme.dart`、`app_ui_localizations.dart`、`ui_prefs_provider.dart` 的 Prism 引用保留到 C 清尾；不提前删。

---

## 3. 主题、token 与共享组件

### 3.1 `EchoTokens`（`lib/ui/theme/echo_tokens.dart`）

唯一色值定义处。`scheme(brightness)` 返回完整 `ShadColorScheme`（字段按 `UI.md §2.2`，zinc 中性）；页面只经 `EchoTokens.of(context)` 取 `scheme` 与自定义 token，不出现裸 `Color(0x…)`。

必须显式覆写的库默认（否则蓝/对比度不达标）：

| 字段 | 亮 | 暗 | 原因 |
|---|---|---|---|
| `selection` | `#D4D4D8` | `#3F3F46` | 库默认蓝 |
| `input` | `#8B8B93` | `#71717A` | 表单边界 3:1 |
| `mutedForeground` | `#6B6B73` | `#A1A1AA` | 压 muted 底 ≥4.5:1 |
| `destructive` / `destructiveForeground` | `#DC2626` / `#FAFAFA` | `#F87171` / `#18181B` | 唯一彩色；白字对比度 |
| `custom`：`ink` / `inkForeground` / `inkMuted` / `inkBorder` / `destructiveInk` | 按 `UI.md §2.2` | 同左 | 墨块、HUD、危险文字档 |

- `speakerInk`：5 级中性灰（`UI.md §2.2`），静态常量；不再用色相区分说话人。
- `EchoRadii`：4 / 6 / 8 / 12 / 16 / 9999；`EchoShadows`：sm/md/lg（`UI.md §2.3` 精确值）。
- `EchoTokens.transparent`：自绘件透明值（避免页面写 `Color(0x00000000)`）。

### 3.2 `EchoShadTheme`（`lib/ui/theme/echo_shad_theme.dart`）

`ShadThemeData` 单一收口，`light()/dark()` 为 `static final`（`ShadThemeData` 有值相等，避免重建时触发 200ms 主题动画）。

- `brightness`、`colorScheme: EchoTokens.scheme(...)`、`radius: BorderRadius.circular(6)`、`disabledOpacity: .5`。
- `textTheme: ShadTextTheme(family: 'packages/shadcn_ui/Geist', ...)`：13 档全部显式给值，每个 slot 加 CJK 回退（`PingFang SC` / `Noto Sans SC` / `Noto Sans CJK SC`）；不新增字体资产。
- 组件槽位：
  - `cardTheme`：`card` 底、`border` 1px、圆角 8、`shadows: const []`（库默认 `ShadShadows.sm` 会经 merge 回填，必须显式空数组而不是 null）；页面/卡片不投影。
  - `inputTheme`：15/22、占位 `mutedForeground`、`input` 1px 边框、聚焦 2px `ring`、高度 40。
  - `switchTheme`：44×24、拇指 `background`、开 `primary`、关 `muted`；未选态 1px `input` 描边由 `EchoSwitch` 逐值传（主题无法只画未选态描边）。
  - `dialogTheme` / `alertDialogTheme`：圆角 8、内边距 24、`shadows: lg`、`popover` 底、`border`；确认框约束 512，设置弹窗在调用处显式 960×640。
  - `popoverTheme`：`popover` 底、`border`、圆角 8、`shadows: md`、内边距 4。
  - `buttonSizesTheme`：lg 44/32、regular 40/16、sm 36/12、icon 40×40；主/次/描边/幽灵/链接/危险六变体沿用库变体，颜色由中性 scheme 推导。
  - `tooltipTheme`：`primary` 底 + `primaryForeground` + 12、圆角 4、padding 4/8。
  - `progressTheme`：高 8、轨道 `muted`、填充 `primary`、圆角 full；不确定进度由 `EchoBusyIndicator`/`ShadProgress(value:null)` 承载。
  - `sonnerTheme`：顶部居中（库默认右下，必须改）、padding 16；3s 自动消失由 `EchoBanner` 传 `ShadToast.duration`。
- `ShadBadge.destructive` 库默认实心红（`default_theme_variant.dart:200-204`）；UI 要 10% 淡底 + 35% 边框，用 `EchoBadge`/`TriageBadge` 显式传色实现。

### 3.3 `EchoTextStyle`（`lib/ui/theme/echo_text_style.dart`）

13 档语义与旧 `AppTextStyle` 一致，字号按 `UI.md §2.4`；默认 `foreground`，需要次级色时页面 `copyWith(color: scheme.mutedForeground)`。

| # | Token | 规格 | 字体 | Shad 基底 |
|---|---|---|---|---|
| 1 | `display` | 40 / 48 · 600 | 无衬线 | `h1Large` |
| 2 | `largeTitle` | 34 / 42 · 600 | 无衬线 | `h1` |
| 3 | `title1` | 28 / 36 · 600 | 无衬线 | `h2` |
| 4 | `pageTitle` | 24 / 32 · 600 | **衬线** | `h3` |
| 5 | `title2` | 22 / 30 · 600 | 无衬线（周总结用衬线变体） | `custom['title2']` |
| 6 | `title3` | 20 / 28 · 600 | 无衬线 | `h4` |
| 7 | `headline` | 18 / 26 · 600 | 无衬线 | `large` |
| 8 | `body` | 16 / 26 · 400 | 无衬线 | `p` |
| 9 | `callout` | 15 / 22 · 400 | 无衬线 | `custom['callout']` |
| 10 | `subheadline` | 14 / 20 · 500 | 无衬线 | `small` |
| 11 | `footnote` | 13 / 18 · 400 | 无衬线 | `muted` |
| 12 | `caption1` | 12 / 16 · 400 | 无衬线 | `custom['caption1']` |
| 13 | `caption2` | 11 / 15 · 500 | 无衬线 | `custom['caption2']` |

- API 仿旧 `AppTextStyle.slot.of(context)`，降低 179 处消费点改写成本；另提供 `EchoTextStyle.serif(...)`（品牌 15/600、日历月标题 15/22/600、Markdown 正文 16/29）与 `EchoTextStyle.mono(...)`（计时、时间戳、计数、模型体积，`tabularFigures`）。
- 搜索片段标题按 D2 用无衬线 16/22 · 500；日历月标题保留衬线。

### 3.4 应用级文字缩放（`lib/ui/theme/echo_text_scale.dart`）

- 与 Prism 现有行为逐字对齐：`factor = (应用档位 ?? platformDispatcher.textScaleFactor).clamp(0.85, 1.6)`，然后用 `MediaQuery.copyWith(textScaler: TextScaler.linear(factor))` **替换**系统 scaler。应用档位是“替代”不是“相乘”；现有“应用 1.5 / 系统 2.0”最坏组合实际落在 1.5（系统 2.0 且应用为 null 时钳到 1.6）。本轮保持该语义，不改产品行为。
- 只读 `platformDispatcher`（不读继承的 MediaQuery），保证测试 `textScaleFactorTestValue = 2.0` 仍生效；`pumpPage` 与 `TodayEchoApp` 共用同一 wrapper。
- HUD 用 `MediaQuery.withNoTextScaling` 固定 1.0，忽略应用级与系统缩放（D3）；270×270 按 1.0 验收。

### 3.5 共享组件契约（批 0）

| 组件 | 责任 | 关键实现约束 |
|---|---|---|
| `EchoPressable` | 整行/卡片可点、hover/press/focus | `FocusableActionDetector` + `MouseRegion` + `GestureDetector`；hover `accent` 底、焦点 2px `ring`、键盘 Enter/Space；不画 Material ink |
| `EchoListRow` | 标准行（设置/时间线/列表） | 高 ≥56、padding 12/16、leading 20 `mutedForeground`、title 14/500、subtitle 12.5、trailing、1px 分隔线；`onTap` 走 `EchoPressable` |
| `EchoDialog` | 确认/危险确认/输入/自定义 | 包 `showShadDialog`：显式 `barrierColor`（亮 45% / 暗 65%）、`ShadDialog`/`ShadDialog.alert`、512 约束、24 padding、右对齐动作；输入框 `ShadInput` + 取消/确认；保留 `Key('settings-dialog-*')` 等 |
| `EchoBanner` | 轻提示（成功/失败） | 走 `ShadSonner.of(context).show(ShadToast(...))`；顶部居中、3s；成功中性 check，失败 `destructive`/`destructiveInk`；无 host 时 no-op |
| `EchoSegmented<T>` | 分段/过滤/页内 tab | `ShadToggleGroup<T>` + controller；外部值变化时同步 controller（库是 stateful initialValue）；容器 `muted`、选中 `card` + `shadow-sm`；支持计数、省略 |
| `EchoPopupMenu<T>` | 下拉/菜单 | `ShadPopover` + 内部 controller（构造断言：controller XOR visible）；触发 40 高、`input` 1px、值 14/500、尾部 chevron；菜单 32 高、圆角 4、hover `accent`、选中 check |
| `EchoSpinner` | 14px 行内/按钮加载 | 无库组件，自绘 2px 环 + 一段透明；`semanticLabel` 必填；`disableAnimations` 时静止 |
| `EchoBusyIndicator` | 处理中三根条纹 / 不确定进度 | 2px 竖条、错峰 0.15s；`disableAnimations` 时静止；不转圈 |
| `EchoEmptyState` | 空态 | 48 圆 `muted` 底 + 20 图标 + 标题 15/600 + 说明 13 + 一个出口 |
| `EchoSkeleton` | 首载骨架（可选用于已有加载态） | `muted` 块、12 高、圆角 4、1.6s 呼吸；`disableAnimations` 静止；不遮罩全页 |
| `EchoPageRoute` | 子页转场 | 200ms 淡入 + 8px 上移，替代 `CardPageRoute`；`opaque: true`；主壳设置 `ShadApp.pageRouteBuilder` |
| `EchoScaffold` / `EchoAppBar` | 模型页/详情页壳 | 无 Material；`background` + `SafeArea` + 56 高 bar + 返回 `ShadIconButton`；内容 max-width |
| `EchoIcons` | 图标映射 | Glyphs → Lucide：`pin→pin`、`sort→arrowUpDown`、`check→check`、`search→search`、`picker→settings`、`caretDown→chevronDown`、`chevronBack→chevronLeft`；`EchoIcon` 默认 16、显式色 |
| `EchoStatusDot` / `EchoStatusChip` | 状态语义唯一落点 | 录制 = 实心点/反色胶囊；监听 = 空心环/描边；暂停/停止 = 描边 + 暂停竖条/停止方块；状态卡常亮，呼吸只在 HUD |
| `TriageBadge` / `StatusBadge` / `LiveBadge` | 三分类/处理状态/录制徽标 | 处理中 `outline` + 条纹；待确认 `outline`；已确认 `secondary` + 勾；最近删除 10% `destructive` + 35% 边框 + `destructiveInk`；录制 `primary` 反色 |
| `SpeakerTimeline` / `LiveWaveform` / `BlinkingCaret` | 自绘件换 token | 说话人五级灰（55% 不透明）替代五色；播放头/已播层用前景色；波形 48 柱、柱 3、gap 3；光标 `foreground` |

### 3.6 状态语义落点（AUDIT §6.1 / PRODUCT §4.1）

- 今天页头胶囊、录音状态卡、HUD 状态点三处共用 `EchoStatusDot`/`EchoStatusChip` 的同一映射；不再各自取色。
- 录制：实心前景点 + 反色胶囊；监听：空心环 + 描边；处理中：描边徽标 + 三根条纹；待确认：描边 + 中性计数角标；已确认：`secondary` + 勾；最近删除/失败：唯一红；暂停/停止：描边 + 次要文字。
- 计数角标改中性反色（D4），红只给删除/错误。

---

## 4. 目录落点与旧文件处置

### 4.1 新增文件

```
lib/ui/theme/
  echo_tokens.dart          # ShadColorScheme/custom/speakerInk/radii/shadows
  echo_shad_theme.dart      # ShadThemeData light/dark + 组件槽位
  echo_text_style.dart      # 13 档 + serif/mono
  echo_fonts.dart           # NotoSerifSC/JetBrainsMono/Geist 族与回退
  echo_text_scale.dart      # 应用级缩放（替代旧 _TextScale 语义）
lib/ui/widgets/
  echo_pressable.dart  echo_list_row.dart  echo_dialog.dart  echo_banner.dart
  echo_segmented.dart  echo_popup_menu.dart  echo_spinner.dart  echo_busy_indicator.dart
  echo_empty_state.dart  echo_skeleton.dart  echo_page_route.dart
  echo_scaffold.dart  echo_icons.dart  echo_status.dart  echo_badge.dart
  echo_markdown.dart        # 批 A：gpt_markdown 显式主题（仅 summary 用）
lib/ui/adaptive/
  echo_sidebar.dart  echo_dock.dart  echo_view_scope.dart
lib/ui/hud/
  hud_shad_app.dart         # HUD 透明根（批 0）
test/
  shad_theme_test.dart  echo_widgets_test.dart  hud_transparent_test.dart
```

### 4.2 旧文件处置

| 旧文件 | 处置 | 说明 |
|---|---|---|
| `lib/ui/theme/theme.dart` | barrel：导出 `echo_*` | legacy export 已随 C 清尾删除 |
| `lib/ui/theme/legacy_prism_theme.dart` | 已删除（C 清尾） | 旧 `EchoColors`/`EchoPrismTheme` 不再存在 |
| `lib/ui/app.dart` | 根换 `ShadApp`；loading/error 换 `EchoSpinner`/`EchoTextStyle`；builder 接 textScale/ViewScope | 三态、locale、title、prompt host 行为不变 |
| `lib/ui/adaptive/adaptive_scaffold.dart` | **重写视觉层**；导航拆 `echo_sidebar.dart`/`echo_dock.dart` | 840/4+设置/5/220/70/250ms/角标/IndexedStack 契约不变 |
| `lib/ui/adaptive/app_view_scope.dart` | 提供 `EchoViewScope` | 旧 `prism.ViewScope` 已随清尾删除 |
| `lib/ui/hud/hud_sub_app.dart` | `PrismApp` → `HudShadApp`（透明根、暗色、固定 1.0） | 窗口机制/一次创建/bridge 不动 |
| `lib/ui/hud/live_hud.dart` | 内容层替换（状态点/计时/字幕/按钮/描边/pane） | 拖动、pin、滚动跟随、结束本段、暂停原因、无停止监听全部保留 |
| `lib/ui/pages/settings/settings_widgets.dart` | `SettingsSection/SettingsRow/InlineTextField/DropdownAnchor/showEchoInputDialog` 换 `Echo*` | `EchoStepper` 保留自绘换 token |
| `lib/ui/widgets/status_badge.dart` | 内部统一走 `EchoStatusChip` | 保留公开类；不新增消费 |
| `lib/ui/l10n/app_ui_localizations.dart` | 已删除（C 清尾） | `AppLocalizations` 不动 |
| `lib/ui/providers/ui_prefs_provider.dart`、`lib/services/ui_prefs.dart` | `GlassMode/glassModeProvider/liquidGlassOf` 已删除；`UiPrefs` 只读写 `textScale`，旧 `glass` 键忽略 | 清尾后事实 |
| `lib/ui/pages/settings/settings_sections.dart` | 外观组只剩「文字大小」；其余 12 组迁移 | 文案沿用 l10n |
| `apps/today_echo/tool/gen_icons.py` | `INK_BLOCK` = `#1C1B18`、`WAVE_RGB` = `#F1EEE8`（纸白） | 输出 macOS/Android 全套，授权见 §9 |
| `apps/today_echo/pubspec.yaml` | `prism_ui` 已移除；`shadcn_ui ^0.61.2`、`material_ui ^1.11.1`、`gpt_markdown ^1.4.1` 入 lock | 锁文件以 `flutter pub get` 结果为准 |

### 4.3 明确不新增

- 不新增第三方导航/Spinner/Skeleton 包；应用侧自建。
- 不新增字体资产、不新增 ARB 文案（玻璃设置删除后旧键可留）。
- 不引入 go_router/URL 路由；`currentTabIndexProvider` + `EchoPageRoute` 保持现状。
- 不恢复主窗玻璃、不做 HUD 缩放设置、不做导出/提醒/总结进度等新功能。

---

## 5. 批次拓扑（单 worktree、不 commit、单模块流程）

### 5.0 总规则

1. 全部改动在 `.worktrees/wt_shadcn`；每批结束只做 `git diff --stat`/`git status` 自查，不 commit/push。
2. 批 0 必须先完成并验收；批 A/B/C 文件域互不重叠，可在同一 worktree 并行编辑；TEAM 的“单模块流程”优先，建议串行 A→B→C，若并行则遵守 §5.5。
3. `prism_ui` 依赖、`legacy_prism_theme.dart`、`echo_prism_bridge.dart`、`app_ui_localizations.dart`、`ui_prefs` 玻璃驱动保留到 **C 清尾**；提前删会让 36 个文件/测试断编译，失去逐批验证。
4. 迁移期 `EchoPrismBridge` 让未迁移页面继续按 Prism 主题渲染（读 Shad 亮度）；已迁移页面忽略它。**它是临时脚手架，C 清尾必须删除**，不能作为长期双主题方案。
5. 每批只改自己文件域；共享契约（§0.3）只读。

### 5.1 批 0：共享层、根壳、测试壳（串行，先行）

**目标**：新主题/根壳/共享组件可用，旧页面经 Prism 桥继续可运行；HUD 换透明根；图标脚本去蓝。

| 子项 | 文件/动作 | 验收 |
|---|---|---|
| 0.1 依赖 | `apps/today_echo/pubspec.yaml`：+`shadcn_ui ^0.61.2`、+`material_ui ^1.11.1`、`gpt_markdown ^1.4.1`；保留 `prism_ui` | `flutter pub get` 成功；`pubspec.lock` 记录版本 |
| 0.2 主题 | `theme.dart` 重写；新增 `echo_tokens/echo_shad_theme/echo_text_style/echo_fonts/echo_text_scale`；新增 `legacy_prism_theme.dart` 并导出 | 亮暗 `ShadThemeData` 可构建；无蓝/青瓷；`selection` 等覆写 |
| 0.3 过渡桥 | `echo_prism_bridge.dart`：`prism.Theme` + `ButtonTheme.merge` + `DefaultTextStyle` + `BannerHost`（HUD 可关 banner）；`DefaultTextStyle` 用 `Builder` 在 `prism.Theme` 之下解析 body 样式 | 旧页面在 `ShadApp` 下正常渲染；新页面忽略 |
| 0.4 共享组件 | `echo_*`（§3.5）、`TriageBadge`/`StatusBadge`/`SpeakerTimeline`/`LiveWaveform`/`BlinkingCaret` | 组件测试通过；无裸色；Key/语义保留 |
| 0.5 根壳/导航 | `app.dart` 换 `ShadApp`；`adaptive_scaffold` 重写；新增 `echo_sidebar/echo_dock/echo_view_scope`；`run_app.dart` 错误页 | 840/4+设置/5/220/70/250ms/角标/IndexedStack 全保留；旧页面可点 |
| 0.6 HUD 根 | `hud_sub_app.dart` → `HudShadApp`（透明 `backgroundColor`、`opaque:false` 路由、永远暗色、`withNoTextScaling`、过渡桥包 `LiveHud`；delegates 含 `AppLocalizations` + 过渡期 `AppUiLocalizations`） | 四角透明、内容层圆角 16、无 Scaffold/Material 底；旧 HUD 行为不变 |
| 0.7 测试壳 | `test/helpers.dart`：`pumpApp`/`pumpPage`/`pumpPageNoSettle` 换 `ShadApp` + `EchoTextScale` + `AppViewScope` + `EchoPrismBridge`；`themeMode` 过渡收 `prism.ThemeMode` | 141 处调用不批量改；旧页面测试继续绿 |
| 0.8 测试 | 重写 `theme_test`（新 token/13 档/无蓝/对比度）；新增 `shad_theme_test`、`echo_widgets_test`、`hud_transparent_test`；更新 `widgets_test`、`speaker_timeline_test`、`adaptive_test`、`app_shell_test` 的根/壳类型断言（`app_shell_test` 的搜索框断言改为 `EditableText`，避免 B 批再改）；`router_test` 冒烟 | 批 0 测试集绿 |
| 0.9 图标 | 改 `tool/gen_icons.py` 色值；执行生成（授权见 §9） | 图标墨块 + 纸白声纹；macOS/Android 全套 |

**批 0 文件域**：`pubspec.yaml`、`lib/ui/theme/**`、`lib/ui/widgets/echo_*`、`lib/ui/widgets/triage_badge.dart`、`status_badge.dart`、`speaker_timeline.dart`、`live_waveform.dart`、`blinking_caret.dart`、`lib/ui/adaptive/**`、`lib/ui/app.dart`、`lib/run_app.dart`、`lib/ui/hud/hud_sub_app.dart`、`lib/ui/hud/hud_shad_app.dart`、`test/helpers.dart`、上述测试、`tool/gen_icons.py`。

**验证**：`dart analyze` 零告警；`dart format --output=none --set-exit-if-changed .` 无 diff；`cd apps/today_echo && flutter test`（批 0 测试集；桥保证旧页面测试仍绿）。macOS：`flutter run -t lib/main_demo.dart -d macos` 看新壳/主题；HUD 真机透明/毛玻璃另起（见 §8）。

### 5.2 批 A：今天 + 总结

**文件域**：
`lib/ui/pages/today/{today_page,clip_card,recording_status_card,calendar_panel,date_switcher}.dart`、`lib/ui/pages/summary/summary_page.dart`、新增 `lib/ui/widgets/echo_markdown.dart`；测试 `today_page_test`、`recording_status_card_test`、`calendar_test`、`clip_card_retranscribe_test`、`head_layout_test`、`summary_page_test`。

**内容**：
- 今天：页头衬线日期 + 箭头 + 状态胶囊 + 总结按钮；过滤分段；状态卡（墨块/计时/波形/结束本段/立即处理）；时间线行；LiveClip；日历（选中/今天/确认日/打点/月标题衬线）；空/加载/错误态；就地播放。
- 总结：日/周切换；未配模型引导；待生成/生成中/完成/失败；`EchoMarkdown` 显式主题（标题/代码/链接/引用/表格/checkbox/alert；正文 `GptMarkdown(style:)` 衬线 16/29；CAUTION 用 `destructiveInk`，其余中性）；隐私面板；重新生成/链接弹窗；周打点。
- 对话框/Toast 全部走 `EchoDialog`/`EchoBanner`；保留 `summary-today`、`generate-now`、`generate-weekly`、`openSettingsEntry` 行为。

**验证**：analyze/format；`flutter test test/today_page_test.dart test/recording_status_card_test.dart test/calendar_test.dart test/clip_card_retranscribe_test.dart test/head_layout_test.dart test/summary_page_test.dart`；`flutter run -t lib/main_demo.dart -d macos` 走今天/总结；gpt_markdown 明暗各一次。

### 5.3 批 B：归置 + 搜索 + 片段详情

**文件域**：
`lib/ui/pages/sort/sort_page.dart`、`lib/ui/pages/search/search_page.dart`、`lib/ui/pages/segment/segment_detail_page.dart`；测试 `sort_page_test`、`search_page_test`、`segment_detail_test`。

**内容**：
- 归置：两 tab 分段 + 计数；待确认展开就地播放；是正事/不是正事/反悔；最近删除倒计时（4 高 `destructiveInk`）、恢复、彻底删除二次确认；流错误保持现状（不扩范围）。
- 搜索：`ShadInput` 整宽搜索框（leading search / trailing clear）；300ms 防抖；按天分组；命中前景加粗/淡底（非蓝）；包含最近删除开关；加载更多/没有更多；空态建议；点命中进详情定位。
- 片段详情：`EchoScaffold/EchoAppBar`；`ShadSlider`（controller，按秒 `divisions`，拖动标签）；音源/倍速 `EchoSegmented`；说话人五级灰标签；播放/暂停；错误/无文字稿。
- 保留 Key（`confirm-clip`/`reject-clip`/`recover-clip`/`purge-clip`/`search-field`/`search-include-trashed` 等）。

**验证**：analyze/format；`flutter test test/sort_page_test.dart test/search_page_test.dart test/segment_detail_test.dart`；macOS 手走归置/搜索/详情。

### 5.4 批 C：设置、模型、首启、提示、HUD 内容

**文件域**：
`lib/ui/pages/settings/{settings_page,settings_dialog,settings_sections,settings_widgets,llm_providers_section,storage_path_row,about_section}.dart`、`lib/ui/models/{models_page,model_setup_panel}.dart`、`lib/ui/pages/onboarding/onboarding_page.dart`、`lib/ui/widgets/{privacy_flow,crash_report_prompt,changelog_prompt}.dart`、`lib/ui/hud/live_hud.dart`；测试 `settings_page_test`、`settings_dialog_test`、`settings_about_test`、`storage_path_row_test`、`models_page_test`、`onboarding_test`、`crash_report_prompt_test`、`services/changelog_prompt_test`、`hud/live_hud_test`、`app_test`、`l10n_test`、`text_scale_test`、`ui/full_journey_test`。

**内容**：
- 设置：12 组、5 类目；桌面 960×640 双栏弹窗（左列 176、右栏 24、底部关闭）；窄屏全屏（窄单列、宽每类目两列、隐私通栏）；「已保存」`EchoBanner`；外观只剩文字大小；删除玻璃档位行与驱动；LLM 供应商域/密钥显隐/飞书下拉/存储路径/更新/关于全部换 `Echo*`。
- 模型/首启：环境检查、四档、下载清单/进度/暂停/失败、实时字幕模型；三步引导、隐私流向图（中性 + 锁/云）、权限行、错误行。
- 提示：崩溃/更新说明弹窗走 `EchoDialog`；无新流程。
- HUD：状态点（实心/空心）、计时等宽、pin、波形、滚动字幕、暂停原因、结束本段/打开主窗口；`ink` 74% + `inkBorder` 1px + 圆角 16；固定 1.0；拖动/点按/无停止监听不变。
- 玻璃删除：`GlassMode`/`glassModeProvider`/`liquidGlassOf`/设置行/`ui_prefs` 旧键忽略（下次写入只留 `textScale`）；`app_ui_localizations.dart` 删除；`AppUiLocalizations` 测试组删除。

**验证**：analyze/format；`flutter test` 上述文件 + `test/ui_prefs_test.dart`；macOS 设置弹窗/模型页/引导/HUD 手走；textScaler 2.0 检查。

### 5.5 并行与冲突（合并拓扑）

- **唯一共享写入点**：批 0 的 `theme/**`、`app.dart`、`adaptive/**`、`widgets/echo_*`、`widgets/{triage_badge,status_badge,speaker_timeline,live_waveform,blinking_caret}.dart`、`helpers.dart`、`hud_sub_app.dart`、`hud_shad_app.dart`。批 A/B/C **只读**，不得改。
- **页面间依赖**：`summary_page` import `today_page.openSettingsEntry` → 同批 A；`today_page`/`settings_dialog` import `models_page` → C 只读保留 `ModelsPage` API；`adaptive_scaffold` import `settings_sections`/`settings_dialog` → C 只读保留 `SettingsGroupId`/`showSettingsDialog`。
- **冲突矩阵**：

| 文件/符号 | 批 0 | A | B | C | 清尾 |
|---|---|---|---|---|---|
| `theme.dart`、`echo_prism_bridge.dart`、`app.dart`、`helpers.dart` | 写 | 读 | 读 | 读 | 写/删 |
| `settings_sections.dart`、`settings_dialog.dart` | 读 | 读 | 读 | 写 | — |
| `today_page.dart` | 读 | 写 | 读 | 读 | — |
| `summary_page.dart` | — | 写 | — | — | — |
| `models_page.dart` | — | 读 | — | 写 | — |
| `hud_sub_app.dart` / `hud_shad_app.dart` | 写 | — | — | 读 | 写（去桥） |
| `live_hud.dart` | — | — | — | 写 | — |
| `pubspec.yaml` / lock | 写（+依赖） | — | — | — | 写（−prism） |
| `app_ui_localizations.dart` / `ui_prefs*` | 读 | 读 | 读 | 写 | 删 |

- 并行时：各批只跑自己的测试文件；不要在全仓同时跑 `dart format .`/`flutter test`；最终由一人串行跑全量。**建议仍串行 A→B→C**（TEAM 单模块流程）。
- 每个批在自己的文件域内独立验证；`flutter test` 一律在 `apps/today_echo` 内跑。

### 5.6 批 C 清尾（所有页面/HUD 迁完后，串行）

1. 删除 `echo_prism_bridge.dart`；`app.dart`/`hud_shad_app.dart`/`helpers.dart` 去掉桥。
2. 删除 `legacy_prism_theme.dart` 与 `theme.dart` 的 export；删除所有 `EchoColors/EchoPrismTheme` 引用。
3. 删除 `app_ui_localizations.dart` 与所有 `AppUiLocalizations` 引用；`AppLocalizations` 不动。
4. 删除 `GlassMode`/`glassModeProvider`/`liquidGlassOf`；`UiPrefs` 只留 `textScale`，`glass` 旧键读取忽略；更新 `ui_prefs_test`/`settings_page_test`。
5. `pubspec.yaml` 移除 `prism_ui`；`flutter pub get`；确认 lock 无 prism。
6. `TodayEchoApp.themeMode`/`pumpPage.themeMode` 改 `material_ui.ThemeMode`；同步 4 处测试引用。
7. 全量 `flutter test`、`dart analyze`、`dart format`、机械检查（§6.3）全绿。

---

## 6. 验证命令与闸门

### 6.1 通用命令（真实、可执行）

```bash
# 1) 静态检查（worktree 根）
cd /Users/jiesmart/CodeProjects/today_echo/.worktrees/wt_shadcn
dart analyze

# 2) 格式化（无 diff；串行闸门跑全仓）
dart format --output=none --set-exit-if-changed .

# 3) App 测试（必须在包目录内；不要从 workspace 根跑）
cd /Users/jiesmart/CodeProjects/today_echo/.worktrees/wt_shadcn/apps/today_echo
flutter test

# 4) 单批相关测试（示例，按批次替换）
flutter test test/theme_test.dart test/widgets_test.dart test/adaptive_test.dart test/app_shell_test.dart

# 5) 图标（需授权；cwd 为 apps/today_echo）
python3 tool/gen_icons.py

# 6) 依赖（总指挥确认后）
flutter pub get
```

> `flutter test` 在 workspace 根跑会构建空资产束，历史上导致 shader/字体资产缺失误红；一律进包目录。

### 6.2 每批闸门

| 批次 | 必须通过 | 建议手动 |
|---|---|---|
| 0 | analyze/format；批 0 测试集；`flutter test`（完整，桥保证旧页面绿） | macOS `main_demo` 看新壳/主题；HUD 透明窗真机 |
| A | analyze/format；A 测试集 | `main_demo` 今天/总结；gpt_markdown 亮暗 |
| B | analyze/format；B 测试集 | 归置/搜索/详情手走 |
| C | analyze/format；C 测试集 + `ui_prefs_test` | 设置弹窗/模型/引导/HUD 手走；textScaler 2.0 |
| 清尾 | analyze/format；**全量** `flutter test`；§6.3 机械检查全绿 | macOS 全主线走查（§8） |

### 6.3 机械检查（清尾必跑）

```bash
cd /Users/jiesmart/CodeProjects/today_echo/.worktrees/wt_shadcn/apps/today_echo
grep -rn "prism_ui\|prism\." lib test            # 期望空
grep -rn "GlassMode\|glassModeProvider\|liquidGlass" lib test  # 期望空
grep -rn "echo_prism_bridge\|legacy_prism_theme\|AppUiLocalizations" lib test  # 期望空
grep -rn "package:flutter/material.dart" lib test  # 期望空
grep -rn "package:material_ui" lib                # 仅 3 处根壳：app.dart / run_app.dart / hud_shad_app.dart 的 show ThemeMode
grep -rnE "0x(3B82F6|458AFE|2F6BD8|1D4ED8|60A5FA|8FBBA9|477462|97A1B2|626C7D|945151|B58585|F1EEE8|0D1015)" lib test  # 期望空
grep -rn "Color(0x" lib/ui/pages lib/ui/widgets lib/ui/hud lib/ui/adaptive  # 期望空（token 定义处除外）
grep -rn "PrismApp\|NavigationDock\|NavigationSidebar" lib test  # 期望空
```

另：`find`/`grep` 确认 `GptMarkdownTheme` 与 `GptMarkdown(style:)` 在 `lib/ui/widgets/echo_markdown.dart`（总结页经 `EchoMarkdown` 消费）；`ShadApp` 在 `app.dart`/`hud_shad_app.dart`；HUD 无 `Scaffold`/`Material`。

### 6.4 最终验收

- `dart analyze` 零告警；`dart format --output=none --set-exit-if-changed .` 无 diff。
- `cd apps/today_echo && flutter test` 全绿（26 个测试文件；纯 Dart 包测试未动，不跑也不影响）。
- macOS 真机按 `UI.md §6` 反例清单 + `AUDIT.md L13` 逐条走查；Android 能上则上，不能上如实标注。
- `git status` 只含预期文件；无 commit/push；无根目录运行时产物。

---

## 7. 风险与兜底

| # | 等级 | 风险 | 触发点 | 兜底 |
|---|---|---|---|---|
| R1 | P0 | HUD 透明窗被新壳铺成不透明矩形 | `ShadAppBuilder` 的 `ColoredBox`（`app.dart:772-774`）、`MaterialPageRoute`/Scaffold、`ShadTheme` 背景 | `ShadApp.backgroundColor: transparent`；`pageRouteBuilder` 返回 `opaque:false` 的 `PageRouteBuilder`；HUD 不用 `EchoScaffold`；旧 `LiveHud` 只留 `DecoratedBox`；真机截图查四角 alpha；原生层不动 |
| R2 | P0 | 去蓝不彻底：`selection` 蓝、`gpt_markdown` 落 Material 紫/蓝、设置/对话框残留旧蓝 | 库默认 `selection` 亮 `#B4D7FF`/暗 `#355172`；`GptMarkdownThemeData` 缺项回退 Material；旧 `EchoColors` | `EchoTokens` 显式覆写 `selection/input/mutedForeground/destructive`；`EchoMarkdown` 全字段 + `GptMarkdown(style:)`；清尾 grep 色值；亮暗各验一次 |
| R3 | P0 | 状态语义分不清：录音/监听都做成实心点或颜色 | 状态胶囊、状态卡、HUD 三处各写一套 | `EchoStatusDot/Chip` 单点映射；录制实心、监听空心环、处理中条纹、待确认描边、已确认 secondary + 勾、红只给删除/失败；状态卡常亮、HUD 才呼吸 |
| R4 | P1 | 迁移桥长期残留，页面继续用 Prism 蓝 | `EchoPrismBridge`/`legacy_prism_theme` 未删 | 批 0 起即标记临时；C 清尾删除并 grep `prism` 归零；reviewer 把桥列为 P0 清理项 |
| R5 | P1 | `prism_ui` 提前移除导致 36 文件/测试断编译 | 批 0 删依赖 | 依赖声明保留到 C 清尾；批 0 只新增/升级；`dart analyze` 每批必跑 |
| R6 | P1 | 约 141 处 `pumpPage/pumpApp` 换根引发大面积测试红 | 测试壳从 `PrismApp` 换 `ShadApp` | 批 0 的 helpers 同时挂 `EchoPrismBridge`，旧页面测试继续绿；`themeMode` 过渡收 `prism.ThemeMode`；C 清尾再收口 |
| R7 | P1 | `gpt_markdown 1.4.1` API/主题不兼容 | `GptMarkdownThemeData` 字段变化、正文无槽位、`GptMarkdown` 构造 | 批 A 重写 `EchoMarkdown`；正文 `style:` 显式；明暗各验；`pubspec.lock` 固定 1.4.1 |
| R8 | P1 | `ShadSwitch/Slider/Popover` 构造断言与布局约束 | Slider 要求 `initialValue` XOR `controller`、有界宽度；Popover 要求 `controller` XOR `visible`；Switch 无 `semanticLabel` 参数 | 统一用 controller；Slider 放 `Expanded`/有界容器；Popover 内部建 controller；Switch 包 `Semantics(label:, toggled:)`；共享组件封装断言细节 |
| R9 | P1 | 主题 200ms 插值让测试/截图取到中间色 | `ShadAnimatedTheme` 默认 200ms（`theme/theme.dart:121`），`ShadApp.themeCurve` 只改曲线 | 测试切主题后显式推进 200ms 以上再断言；截图等动画结束；避免过渡帧精确色；HUD 固定暗色无插值 |
| R10 | P1 | 应用级文字大小语义偏差（相乘 vs 替代） | 新 wrapper 误用 `withClampedTextScaling` | 按 Prism 现有实现“替代 + clamp 0.85/1.6”；测试系统 2.0 → 1.6；应用档位 1.5 保持 1.5；HUD 固定 1.0 |
| R11 | P1 | 导航 4/5、840、70、250ms、角标丢失 | 自组侧栏/dock 重写 | 保留 `ValueKey(label)`、`sidebar-settings`、`side-nav-badge-*`、`dock-badge-*`；`adaptive_test`/`router_test` 逐条验；不采用 shadcn 默认断点 |
| R12 | P1 | 设置弹窗 960×640/barrier/双栏被库默认约束 | `showShadDialog` 默认 barrier `0xcc000000`、`ShadDialog` 默认 512 | 显式 `barrierColor` 45%/65%；调用处显式 960×640；左列 176/右栏 24；保留 `settings-dialog-content/close` |
| R13 | P2 | 无 Sidebar/Dock/Spinner/Skeleton/EmptyState 导致临时自造不一致 | shadcn_ui 无这些组件 | 只用 `Echo*` 一套；不引第三方导航包；几何/字号按 `UI.md §4/§5` |
| R14 | P2 | `ShadApp` 自动注入 Material 本地化与旧 AGENTS“Material 已清零”冲突 | 文档旧口径 | 页面仍不 import Material 控件；TECH/后续 docs-sync 记录“ShadApp 底座例外”；`AppUiLocalizations` 在 C 删除 |
| R15 | P2 | `uses-material-design` 被误删导致 gpt_markdown 图标缺字形 | 清理 `pubspec.yaml` 时 | 保留 `uses-material-design: true`；清尾只删 `prism_ui` |
| R16 | P2 | 图标生成越过 loop-dev 写入范围 | 脚本写 `macos/Runner/Assets.xcassets`、`android/.../res` | 见 §9 needs_decision：总指挥执行或临时授权；脚本本身在 `tool/` 可改 |
| R17 | P2 | 并行批次互相覆盖/全仓 format 互相干扰 | 同 worktree 多人 | 按 §5.5 文件域；并行只跑目标测试/目标文件 format；最终一人串行全量 |
| R18 | P2 | 迁移桥的 `prism.Theme` 安装 `IconTheme`，新壳/新页图标继承旧尺寸/颜色 | `EchoPrismBridge` 包住 Navigator | 新组件图标显式 size/color（`EchoIcons`/按钮）；走查看图标是否偏大/偏色；必要时在新壳外包回 Shad 中性 `IconTheme` |

---

## 8. 集成走查形态与阶段 5 入口

### 8.1 单 worktree 内怎么验

1. **批 0 后**：`cd apps/today_echo && flutter run -t lib/main_demo.dart -d macos`：
   - 看新壳：侧栏 4 项 + 左下设置、品牌区、角标中性；839/840 切换；dock 5 项。
   - 看主题：亮/暗（系统切换）、无蓝、卡片描边不投影、按钮/输入/分段/弹窗。
   - 看 HUD：用真实装配（有模型/数据）或 `flutter run -d macos` 开始监听，检查 HUD 四角透明、毛玻璃、圆角 16、拖动、pin、点本体不恢复（旧 HUD 内容经桥渲染；C 后换新内容再走一遍）。
2. **批 A 后**：`main_demo` 走今天/总结：状态胶囊/状态卡、日历、总结 Markdown 明暗、隐私面板、重新生成/链接。
3. **批 B 后**：归置/搜索/详情：就地播放、确认/拒绝、倒计时、载入更多、命中定位、滑块/倍速。
4. **批 C 后**：设置弹窗/全页、模型下载、首启、崩溃/更新弹窗、HUD 新内容；textScaler 2.0 + 应用 1.5 组合。
5. **清尾后**：全量 `flutter test` + macOS 主线逐屏；Android 有设备/模拟器则走 dock/全屏设置/后台录音界面，否则 WALKTHROUGH 标注未验证。

### 8.2 阶段 5 入口

- 走查记录写 `docs/product/shadcn-restyle/WALKTHROUGH.md`；截图放 `docs/product/shadcn-restyle/walkthrough/`（或轮目录既有子目录）。
- 逐条对照：`UI.md §6` 反例 13 条、`AUDIT.md §7 L1–L13`、`CONSISTENCY.md §五` 实现红线、`PRODUCT.md §三` P1–P13。
- 必测：839/840、220/70、dock 5、设置弹窗 960×640、textScaler 2.0 + 应用 1.5、HUD 透明/毛玻璃/拖动/pin/点本体、亮暗、无蓝、红只出现于删除/错误、gpt_markdown 无紫/蓝。
- 无法实测（Android 真机、RTL、系统缺 PingFang/Songti 的回退观感）如实写“未验证”。

---

## 9. out_of_scope 与需要总指挥决定

### 9.1 out_of_scope（明确不做/不在本方案内）

- `packages/**` 八个内部包的领域逻辑、数据 schema、drift 生成物、录音/VAD/降噪/转写/说话人分离/判定/总结/飞书/保留策略。
- `macos/Runner/**` 原生代码与 HUD 窗口机制（透明三清、`NSVisualEffectView`、置顶、全屏、`performDrag`、`setAlwaysOnTop` 等）；`third_party/**`。
- 新功能：导出/导入、待确认提醒、总结实际进度/取消、首启跳过模型、列表懒加载、RTL/Android 专项优化。
- `docs/PRODUCT.md`、`docs/DESIGN.md`、`docs/CONTRIBUTING.md`、`AGENTS.md` 的 Prism 旧描述回写（docs-sync 阶段 6）；本方案只写 TECH.md。
- l10n 文案增删（玻璃设置行删除后旧 ARB 键可暂留）；`app_localizations*.dart` 生成物不手改。
- commit/push、main 分支操作。

### 9.2 needs_decision（不阻塞方案，但开工前需总指挥拍板）

1. **应用图标重生成授权**：`tool/gen_icons.py` 在 loop-dev 可写范围（`tool/`），但运行会写 `macos/Runner/Assets.xcassets/AppIcon.appiconset/**` 与 `android/app/src/main/res/mipmap-*/ic_launcher.png`，二者不在 loop-dev 身份卡的“可以改”范围内（TEAM 禁区含 `macos/Runner` 原生层）。建议：总指挥直接执行一次生成，或临时授权 loop-dev 执行；否则本轮只能改脚本、图标仍为蓝，和“无蓝”交付不一致。
2. **`prism_ui` 移除时点**：建议按本方案放到 C 清尾（而非批 0），以保 36 个文件与 141 处测试调用在迁移中持续可编译。若要求批 0 即删依赖，需要同步改完所有页面/测试，等于取消分批。
3. **`glass` ARB 键**：建议本轮保留不用的 l10n 键（不动生成物），只删设置行/驱动；若要求文案层也清零，需在 C 跑 `flutter gen-l10n` 并接受生成物 diff。

---

## 10. 交接给 loop-dev 的实施顺序

1. 先做批 0 的 0.1–0.3（依赖 + 主题 + 桥），立即跑 `flutter test test/theme_test.dart` 与 `pumpApp` 冒烟，确认旧页面在新根下可渲染。
2. 再做 0.4 共享组件 + 组件测试；再 0.5 根壳/导航 + `adaptive_test`/`router_test`；再 0.6 HUD 根 + 透明测试；最后 0.7/0.8 测试壳与测试更新。
3. 批 A/B/C 按 §5.2–5.4 串行；每批先读 `UI.md` 对应组件/页面章节，再改页面；每批结束跑本批测试 + `git diff --stat` 检查文件域。
4. 只有 A/B/C 全部完成、页面/HUD 无 `prism_ui` 残留后，才做 §5.6 清尾；清尾前不要删桥/legacy/依赖。
5. 每批把新出现的“与 UI.md 不一致”记到 BACKLOG，不在本批扩范围；reviewer 按 P0–P3 只审分配文件域。
