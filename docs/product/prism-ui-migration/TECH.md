# TECH — Prism UI 全量迁移技术方案（prism-ui-migration 轮）

> 依据：PRODUCT.md（14 环主线、拍板 4 项、异常表 M1–M12）、UI.md（Prism 界面规范）、RESEARCH.md（组件映射与 FlClash 接线核实）、`.agents/skills/prism-ui/references/`（锁定 ref `6c47901` 的组件条目）。
> 本文件只写方案与边界，不实现。落点可给到目录级；涉及的具体参数以技能文档条目为准，不凭记忆。
> 用户决定（2026-11-23）：prism_ui 以 git 方式引入、ref `6c47901`；组件用法参照 FlClash 源码；玻璃双端默认 standard；Android 浮动 NavigationDock；旧主题全删不留月色；设置新增「文字大小」接 PrismApp.textScale。

## 0. 范围与总则

- **只动 apps/today_echo 的 UI 层**：`lib/ui/**`、`lib/run_app.dart`、`lib/main_demo.dart`、`test/**` 中 UI 相关测试、`lib/bootstrap/**`（仅本文件明确指定的行）。
- **packages 七包零改动**（core/audio/speech/data/summary/platform/acceptance）；acceptance 若因界面断言需适配，单独小提交（PRODUCT 允许）。
- **providers 层语义不动**：现有 provider 契约与派生关系原样；只新增导航状态与外观偏好 provider（见 §5）。
- **「Material 清零」是终点硬门槛**：环 13 grep 归零（apps/today_echo 内 material import、MaterialLocalizations、go_router）。
- **每块一个可 revert 的提交**；回退粒度=块（M4）。
- 混排期（环 3–12）壳 Prism + 未迁移页 Material，转场不一致是已知代价，不作为缺陷。

---

## 1. 依赖引入（环 2）

### 1.1 写法与落点

只加在 `apps/today_echo/pubspec.yaml` 的 `dependencies`（workspace 单锁，prism_ui 只被 app 消费；packages 不引）：

```yaml
  prism_ui:
    git:
      url: https://github.com/chen08209/prism_ui.git
      ref: 6c47901cc80b5325bdb9650579ca2e000a60b39e
```

- 用完整 commit 全串（技能 quick-start.md 与 FlClash .gitmodules 同指针），不写分支名。
- 提交后 `flutter pub get`（根目录或 app 目录均可，workspace 单 lock 由根解析），锁文件由工具生成，不手改。
- 环 3 退役 go_router 时同一步删 `go_router: ^18.0.2`（与 9 个 lib 文件改点在同一个环，分两个提交：先删引用后删依赖，或同一提交内完成均可，以「该提交后 analyze 零告警」为准）。

### 1.2 版本约束核实

| 项 | prism_ui 要求 | 项目现状 | 结论 |
|---|---|---|---|
| Dart | `>=3.10.0 <4.0.0`（锁定 pubspec.yaml） | workspace 根与 app 均 `sdk: ^3.13.5` | 兼容（3.13.5 ≥ 3.10，<4.0），无冲突 |
| Flutter | `>=3.47.0`（锁定 pubspec） | 环 1 升 3.50.0 | 兼容；**3.47.9 实测编不过**（缺 `ScrollCacheExtent` 导出，技能 quick-start 记录），故环 1 升基线是环 2 的硬前置 |

prism_ui 传递依赖仅 collection / freezed_annotation / path_parsing（RESEARCH 核实，无网络无遥测无原生代码），与现有依赖无重叠冲突预期；若 pub 解析出现意外冲突，报总指挥，不自行加 dependency_overrides。

### 1.3 风险与兜底

- GPL-3.0：git 依赖、不改源码、本机不分发，现阶段无开源义务（RESEARCH §6 备案）；永久不 vendor/fork。
- 锁 ref 不跟 main：任何升级（如 v0.1.3 `7831ade3`）单独提交、单独验收（M9）。
- 环 2 验收：`pub get` 成功、app 编译运行、界面与升级前无差异（尚未接线）。

---

## 2. 根切换方案（环 3，最重一环）

### 2.1 PrismApp 完整装配（替换 `MaterialApp.router`）

落点：`apps/today_echo/lib/ui/app.dart`。对照 FlClash `lib/application.dart`（RESEARCH §三 参数快照）：

```dart
prism.PrismApp(
  navigatorKey: <主窗 navigatorKey，沿用现有全局引用点>,
  theme: EchoPrismTheme.light(),          // §2.3
  darkTheme: EchoPrismTheme.dark(),
  themeMode: themeMode,                    // 沿用入口传入（默认系统）
  locale: locale,                          // 沿用 settings.followSystemLocale/languageTag 逻辑
  supportedLocales: const [Locale('zh'), Locale('en')],
  localizationsDelegates: [
    AppLocalizations.delegate,
    AppUiLocalizations.delegate,           // 新写，§2.4
    GlobalWidgetsLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,  // 过渡期保留，清零步删
  ],
  textScale: uiTextScaleProvider,          // §2.6，null=跟随系统
  minTextScale / maxTextScale: 按 FlClash 口径给钳制（推荐 0.85 / 1.6，走查校准）
  liquidGlass: switch (glassModeProvider) { off => null, standard => prism.LiquidGlassQuality.standard, ultra => prism.LiquidGlassQuality.ultra },
  stackedBanners: !isMobile,               // 桌面堆叠、移动单条（FlClash 口径）
  bannerTopInset: <桌面=windowControls.height 近似或 0，走查校准>,
  builder: (context, child) => AppViewScope(size, isMobile, windowControls, child: child!),
  home: <三态：loading / error / onboarding / 主壳>,   // §2.2
)
```

注意：**不传 routerConfig**（PrismApp 无此参数，RESEARCH 源码核实）；**不传 onGenerateRoute/onNavigationNotification 除非需要**（FlClash 传了 `onNavigationNotification: (_) => true` 与 HomeRoute 起始路由——today_echo 主页用 `home:` 即可，子页用 CardPageRoute 栈，见 §2.2.4）。

### 2.2 go_router 一次性退役：拆法与逐文件

现状：9 个 lib 文件引用 go_router（router.dart / app.dart / adaptive_scaffold.dart / settings_page.dart / settings_dialog.dart / clip_card.dart / today_page.dart / search_page.dart / summary_page.dart）+ 3 个测试文件（router_test / settings_dialog_test / search_page_test）。

#### 2.2.1 导航状态：StatefulShellRoute 5 Tab indexedStack → Riverpod 状态切页

- 新建 `lib/ui/providers/nav_providers.dart`（或并入 providers.dart）：`currentTabIndexProvider = NotifierProvider<CurrentTabIndex, int>`（0–4，语义对齐 `BranchIndex`：today/sort/summary/search/settings）。
- 页面容器用 **IndexedStack**（等价物，保住各 Tab 的 State/滚动位置，与 go_router indexedStack 语义一致）；`prism` 侧仅换壳不换容器语义。
- `BranchIndex` 常量保留定义（从 router.dart 移到 adaptive 壳或 nav_providers）。
- Tab 切换 = `ref.read(currentTabIndexProvider.notifier).set(i)`，不再有 URL。

#### 2.2.2 壳层：adaptive_scaffold.dart 重写为 Prism 双形态

- 桌面（isMobile=false）：`prism.NavigationSidebar`（`destinations/selectedIndex/onSelected/expanded/onToggle`，macOS 传 `windowControls`）；计数角标按 UI.md §4.8 自绘叠 glyph（AdaptiveScaffold 现 1 处真 Material Badge）。
- Android/窄屏：`prism.NavigationDock`（浮动玻璃 dock，拍板 1）+ 固定 `NavigationBar` 仅作回退；正文底部避让 `NavigationDock.insetOf(context)`。
- 设置入口分流保留：桌面宽屏 `showSettingsDialog(context)`；窄屏切 settings Tab。
- 品牌区/隐私注记保留（Prism token 化）；`wideLayoutBreakpoint = 840.0` 与 page_layout 的 840 合并为单一常量（两处现重复，环 3 统一到 page_layout 或新常量文件）。

#### 2.2.3 子页路由：CardPageRoute 栈

- 片段详情 / 模型页 / 全屏设置页：一律 `Navigator.push(context, prism.CardPageRoute(builder: (_) => Page(...)))`（Prism 卡片转场，UI.md §4.1；宽屏也走卡片转场，转场不一致按混排期代价处理）。
- `?t=` 初始定位参数：不再有 URI；`SegmentDetailPage(recordingId, initialSeek)` 由调用方直接传构造参数（clip_card / search_page 已有 positionMs 值）。
- 弹窗内跳子页（settings_dialog「本机语音模型」）：先 pop 弹窗再 push（保留现有「先关弹窗再 push」语义，去掉 GoRouter.maybeOf）。

#### 2.2.4 逐文件改法

| 文件 | 现引用 | 改为 |
|---|---|---|
| `lib/ui/router.dart` | buildRouter / StatefulShellRoute / GoRoute×7 | **整个删除**；BranchIndex 移到 nav_providers；无 URL 需求（M10：本机应用无深链） |
| `lib/ui/app.dart` | appRouterProvider、GoRouterHolder、MaterialApp.router×2 | **PrismApp**（§2.1）；删除 router 持有；loading/error/onboarding 三态也进 PrismApp 的 home 分支（loading 用 Prism 加载页、error 用 Prism 错误页、onboarding 保留 Material 页混排） |
| `lib/ui/adaptive/adaptive_scaffold.dart` | StatefulNavigationShell、goBranch | **重写为 Prism 壳**（§2.2.2）；goBranch → tab provider set；onOpenSettings 分流保留 |
| `lib/ui/pages/settings/settings_page.dart:123` | context.push('/models') | Navigator push ModelsPage（CardPageRoute） |
| `lib/ui/pages/settings/settings_dialog.dart:79` | GoRouter.maybeOf(context)?.push('/models') | 先根 Navigator pop 弹窗，再 push ModelsPage（顺序保持：弹窗压住子页的旧坑不重踩） |
| `lib/ui/pages/today/clip_card.dart:620` | GoRouter.of(context).push('/segment/$id') | push SegmentDetailPage(recordingId: id) |
| `lib/ui/pages/today/today_page.dart:36,297,454` | push('/settings')、push('/summary')、push('/models') | 分别改：窄屏切 settings Tab / push SummaryPage / push ModelsPage（36 行的「打开设置统一入口」分流逻辑保留：桌面弹窗、窄屏切 Tab） |
| `lib/ui/pages/search/search_page.dart:485` | context.push(uri 带 ?t=) | push SegmentDetailPage(recordingId, initialSeek)（uri 解析改为直接传参） |
| `lib/ui/pages/summary/summary_page.dart:560,601` | GoRouter.maybeOf?.go('/sort')、go('/') | 切 Tab（写 currentTabIndexProvider：归置 / 今天） |

- 子页初始参数不再从 URI 解析：`router_test.dart` 里「?t= 解析」用例改测构造参数直传语义（或删除，改由 SegmentDetailPage 构造参数测试覆盖）。

### 2.3 主题层：theme.dart 443 行 → Prism ThemeData

落点：`lib/ui/theme/theme.dart` 重写为 Prism 主题 + 旧 token 消费点过渡。

#### 2.3.1 新主题（对齐 UI.md §2.2/§2.3）

```dart
prism.ThemeData(
  colorScheme: prism.ColorScheme.fromSeed(
    seedColor: const Color(0xFF3B82F6),   // 蓝（2026-11-24 主色换蓝，EchoColors.seed/recording）
    brightness: <light|dark>,
    style: prism.ColorStyle.tinted,        // 首选；走查偏艳则回退 soft（一次只改这一参数）
  ),
  scaffoldBackgroundColor: <亮 0xFFF1EEE8 / 暗 0xFF0D1015>, // paper / night
  fontFamilyFallback: prism.appFontFamilyFallback,          // 中日韩回退链
  // visualDensity / tapTargetSize 用 Prism 平台默认（桌面 compact+shrinkWrap，Android standard+padded）
)
```

**语义色不做主题级覆盖（2026-11-23 定夺，重要）**：`ColorScheme` 无 success/warning/destructive 可写字段（6c47901 源码核实，v0.1.3/main 亦同）；`ColorSchemeExtension` 的这三个是只读 getter 且值库内固定（success=绿 0xFF4CAF50 系、warning=橙 0xFFFF9800 系、destructive=iOS 红）。青瓷=监听/确认、青灰=处理中、dangerInk=危险 全部以**页面显式色**表达（UI.md §2.2a）：
- TonalChip 必填 color/foregroundColor 显式传青瓷/青灰/dangerInk；
- 危险按钮用 `style`（ButtonStyle）传 dangerInk 前景色，**不用** `AlertDialog(destructive: true)`；
- Banner 成功/处理中一律 `BannerLevel.info`（中性），**禁用** success/warning 级（库绿/库橙）；
- 走查验收新增：界面不许出现库默认绿/橙（successContainer/warningContainer）。

- `EchoColors` 不整体删除：自绘件与 Ink 档仍要消费（recordingDeep / recordingInk / recordingOn / jadeDeep / slateInk / danger / dangerInk / speakerPalette 五色 / paper / night / inkBlock 语义由 UI.md §3.1 迁移表承接）。**建议**：保留一个瘦 `EchoInk`（或直接留在 theme.dart 的 Prism 版本里）作为「自绘件显式色」的唯一出处，页面不出现裸 `Color(0x…)`（UI.md §3 纪律）；moon 全族 17 色删除（拍板 3）。
- `EchoPalette` / `context.echo`：**不保留薄适配层**（PRODUCT「Material 清零」终点 + 拍板 3 旧主题全删 + 双主题并行被否决 → 适配层会在清零步成为残余债务）。页面取色**全量改消费点**：每个块迁移时把该页 `context.echo.X` 按 UI.md §3.1 迁移表换成 `prism.ColorScheme.of(context)` / `AppTextStyle` / 自绘显式 Ink 档。
  - 消费点规模（实测）：`context.echo` 17 文件约 45 处 + `EchoColors.` 直接引用 143 处；**混排期未迁移 Material 页仍能用 context.echo**——做法：保留 `EchoPalette`（ThemeExtension）注册在**混排期 Material 主题**里（见下），随页迁移逐块摘除，清零步整文件删除。
- **混排期 Material 主题桥**（过渡性，清零步删）：PrismApp 下 Material 页需要 Material ThemeData 祖先。方案：壳层对「未迁移 Tab 的内容」包一层 `Material(theme: EchoThemeMaterial())`（旧 Material ThemeData 构建函数保留在 theme.dart 内、标记 `@deprecated` 过渡件，只喂未迁移页；已迁移页在 Prism 树内不再需要它）。这样混排期 Material 页不崩（M12 明暗正常），清零步删掉桥与旧 Material ThemeData。
  - 注意：PrismApp 是 WidgetsApp 底座，**不提供 Material ThemeData**——Material 组件在无 Material Theme 祖先时会断言。桥不可省（环 3 验收④「未迁移页不崩溃」依赖它）。此桥不是「双主题并行」（不做运行时切换），只是过渡期渲染底座，符合 PRODUCT「混排期按壳 Prism + 页 Material 推进」。
- 字体：`EchoFonts`（serif/mono + fallback）保留常量定义（pubspec fonts 资产不动）；标题/总结正文/计时数字按 UI.md §2.3 页面级显式样式，不进 Prism ThemeData。

#### 2.3.2 明暗

- `themeMode` 沿用入口（默认 system）；PrismApp 内置 ThemeCrossFade 淡入淡出（环 3 验收③）。

### 2.4 本地化：AppUiLocalizations（20 条）+ 三委托 + 日历字符串

- 新写 `lib/ui/l10n/app_ui_localizations.dart`：`class AppUiLocalizations implements prism.UiLocalizations`，20 条 getter（back/cancel/clearSearch/close/copy/cut/dialog/hidePassword/more/noSearchResults/paste/reset/select/search/selectAll/showLess/showMore/showPassword/sort/submit，以锁定 ref 源码为准）映射到自有 ARB。
  - 已核实：`cancel`/`close` 两条 ARB 已有（app_zh.arb 654 key 内存在）；其余 18 条新增 key（中英两份 .arb，**只新增不改不删**——PRODUCT 约定）。key 命名直接复用 UiLocalizations 名称或加 `ui` 前缀（实现时定，两份 .arb 同步）。
  - delegate：仿 FlClash `lib/common/app_localizations.dart` 的 `AppUiLocalizationsDelegate`（`load` 返回 `SynchronousFuture(AppUiLocalizations(...))`，`isSupported` 覆盖 zh/en）。
- 注册（§2.1）：`[AppLocalizations.delegate, AppUiLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalMaterialLocalizations.delegate（过渡期）]`。清零步删 GlobalMaterialLocalizations。
- 日历字符串（M11）：calendar_panel.dart 4 处 MaterialLocalizations 用点（narrowWeekdays / firstDayOfWeekIndex / formatMonthYear / currentDateLabel）→ 新增 ARB key（星期缩写×7、月年格式、今天标签）或 intl DateFormat（app 已有 intl ^0.20.3）。落点环 5（calendar_panel 是今天页组件，随块换掉，清零步只剩 grep 验证）。

### 2.5 ViewScope 接线（AppViewScope 喂断点）

落点：新 `lib/ui/adaptive/app_view_scope.dart`（或并入壳层文件）。

- 模式对齐 FlClash `theme_manager.dart`：`PrismApp.builder` 里 `LayoutBuilder` 量窗口尺寸 → 写 `viewSizeProvider`（keepAlive Riverpod）→ `prism.AppViewScope(size, isMobile: size.width < 840, windowControls: …)`。
- 断点：**沿用 840**（`isMobile = width < 840`，与 wideLayoutBreakpoint/wideContentBreakpoint 统一）。
- `windowControls`：macOS 主窗 = 红绿灯占位（ViewScope 参数，桌面 macOS 非移动视图喂 `Size(70, 28)` 量级、其他平台 `Size.zero`）；HUD 子窗（环 12）固定 `Size.zero`。占位数值实现时按 FlClash `window.dart` 的 macOS 常量核对，走查校准。
- 壳层与页面读 `prism.ViewScope.isMobileOf(context)` / `sizeOf` 代替 MediaQuery 宽判断；`page_layout.dart` 的 `isWideContent` 保留（内部改读 ViewScope，避免重复测量）。

### 2.6 玻璃三档与 textScale 的数据流（Riverpod provider 链路）

- 新增外观偏好 provider（`lib/ui/providers/ui_prefs_provider.dart`，语义新增、不触碰既有 provider）：
  - `glassModeProvider`：`enum GlassMode { off, standard, ultra }`，**默认 standard**（拍板 2，双端）；设置「玻璃档位」行（环 9 落地）写入。
  - `uiTextScaleProvider`：`double?`，null = 跟随系统；设置「文字大小」行（环 9 落地，拍板 4）写入；持久化。
- 持久化落点：沿用「数据根 config/llm.json」同族先例，新增 `config/ui_prefs.json`（`{glass: "standard", textScale: 1.0}` 等），读写走 echo_platform 或 app 层小工具（**不新增依赖**；读写归属 UI 层偏好服务，落点 `apps/today_echo/lib/services/ui_prefs.dart` 或 ui/providers 内，实现时定；dataRoot 路径从现有 bootstrap 装配处取，不新建原生能力）。
- 链路：设置行 → provider set → `ui_prefs.json` 落盘 → `PrismApp(liquidGlass / textScale)` watch 重建 → 即时生效；启动时先读文件再装配 PrismApp（零配置默认 standard / null）。
- 玻璃降级（M1）：库内自动「只磨砂不折射」，无需代码；Android 走查专项（M2 必验项）。

### 2.7 环 3 提交粒度（可 revert）

- 建议 3 个小提交（同环、先后可独立 revert）：① 依赖（pubspec）+ 主题/本地化（theme.dart 重写、AppUiLocalizations、ARB 新增）；② 壳层 + 导航（adaptive_scaffold 重写、app.dart PrismApp、router.dart 删除、9 文件改点）；③ 测试追平（helpers、router_test 改写）。
- 环 3 验收（PRODUCT）：5 Tab 可切换、录音→总结→搜索冒烟通、明暗切换生效、textScaler 2.0 壳不溢出、全仓无 go_router 引用。

---

## 3. 分块清单（环 4–12）

> 每块：涉及文件 / 组件映射要点（引用 UI.md 章节）/ 验收对照 / 预计提交粒度。除环 4 外每块 1 个提交，块内若需回退按文件域拆 2 个小提交。

### 3.1 环 4 建样张（落点 `lib/ui/showcase/`）

**已下线（2026-11-24）**：样张页（`lib/ui/showcase/`、`test/showcase_test.dart`、`prototype/showcase/showcase-spec.md`）与其调试入口（kDebugMode 侧栏/dock 末尾「样张」destination）已随本轮删除；形态对照职能由 DESIGN.md §4 组件语言与各页面实装承接，不再保留独立对照页。历史要点（原文存档）：调试入口形态（kDebugMode 末尾 destination / 快捷键，不进用户导航）；只用 `prism_ui` + 自绘保留件、**不 import material.dart**（showcase-spec 硬约束）；玻璃对照区 `LiquidGlassScope.quality` 显式传 standard/ultra。

### 3.2 环 5 迁今天

- 涉及：`pages/today/today_page.dart`、`pages/today/clip_card.dart`、`pages/today/recording_status_card.dart`、`pages/today/date_switcher.dart`、`pages/today/calendar_panel.dart`、`widgets/live_waveform.dart`（自绘保留换 token）、`widgets/status_badge.dart` / `triage_badge.dart`（自绘徽章重写为 MetaChip/TonalChip 内实现，对外 API 不变，UI.md §4.8）。
- 映射要点（UI.md §4.2/§4.3/§4.8/§4.9）：时间线行式列表 → `DecorationListItem`/`ListRow`（trailing 放 `MetaChip` 时长）；录音状态卡 → `Card` + 深色 SurfaceLevel（inkBlock 语义由 UI.md §3.2 承接）；日期切换行 → `prism.IconButton` 形态；日历面板保留自绘换 token（选中=recordingDeep、今日=蓝环（亮色 recordingInk）、确认日=青瓷）+ **MaterialLocalizations 4 用点换 ARB/intl**（M11 提前闭环）；波形柱色=蓝族、静默柱=onSurfaceVariant 淡化档。
- 验收：① 今天页全 Prism（无 Material 痕迹）；② 监听→触发录音→实时字幕→HUD 呼出照常；③ 日历星期/月名正常；④ textScaler 2.0 不溢出、明暗正常；⑤ 840 双栏正常。
- 提交：1 个（today 页涉及文件域集中）。

### 3.3 环 6 迁归置

- 涉及：`pages/sort/sort_page.dart`（`_TabButton` 页内自绘下划线 Tab → `SegmentedControl`，标签带计数；`_TrashCard` 行式列表 → DecorationListItem/TonalChip；确认弹窗**暂留 Material**，弹窗步统一换）。
- 验收：① 归置页为 Prism；② 三分类流转（疑似确认、反悔、恢复、彻底删除二次确认）照常；③ 最新在前排序不变；④ textScaler 2.0 不溢出。
- 提交：1 个。

### 3.4 环 7 迁总结

- 涉及：`pages/summary/summary_page.dart`（`_ViewToggle` 日/周切换 → SegmentedControl；`GptMarkdown` 保留外库**显式配色接线**（M5，见 §5 风险表）；生成/操作按钮 → FilledButton/TonalButton/TextButton.icon；加载 → ActivityIndicator）。
- gpt_markdown 接线具体做法（M5）：Prism 树下无 Material Theme 祖先，`GptMarkdownThemeData.of` 会落到 Material 回落主题（紫色 M3）。用 `GptMarkdownTheme`（gpt_markdown 1.3.4 的 InheritedWidget，theme.dart 已核实）**显式包一层**：`GptMarkdownTheme(gptThemeData: GptMarkdownThemeData(brightness: …, 配色字段逐项接 prism.ColorScheme 与 AppTextStyle), child: GptMarkdown(...))`；标题/正文/代码块/链接/引用配色全部显式，正文衬线（Noto Serif SC）在此落地。两处（日/周总结）同法。
- 验收：① 总结页为 Prism；② 点击生成→流式出字→落盘→通知照常；③ Markdown 正文明暗各验无紫色回落；④ 历史补生成、周总结照常。
- 提交：1 个。

### 3.5 环 8 迁搜索

- 涉及：`pages/search/search_page.dart`（`SearchField`、命中高亮保留、按天分组、加载更多；SplitRow → ListRow title/trailing 插槽；`prism.Switch`「包含最近删除」）。
- 验收：① 搜索页为 Prism；② 命中句高亮、分组、翻页照常；③ 开关生效；④ textScaler 2.0 不溢出。
- 提交：1 个。

### 3.6 环 9 迁设置

- 涉及：`pages/settings/settings_page.dart`、`settings_sections.dart`、`settings_widgets.dart`、`llm_providers_section.dart`、`storage_path_row.dart`、`pages/settings/settings_dialog.dart`（桌面双栏弹窗**本步暂留 Material 壳**，页内行先换；弹窗步统一换）。
- 映射要点：分组行 → `generateSection`/`ListRow`（title/trailing 插槽）；开关×11 → `prism.Switch`（semanticLabel 必填）；滑条 1 处（segment_detail 的 Slider 属环 11）→ `prism.Slider(divisions:)`；`DropdownButtonFormField` 1 处（飞书接收目标 4 选项 open_id/user_id/chat_id/email）→ `PopupAnchor`+`PopupMenu` 自组（UI.md §4.4，当前值行式锚点 + `Glyphs.caretDown`）；密钥输入 → `SecretTextFormField`；「文字大小」「玻璃档位」两行新增于此（§2.6 provider 链路）；旧「主色调变体」行删除（拍板 3）。
- 验收：① 设置页为 Prism；② 供应商增删改、测试连接、拉模型、指派照常；③ 模型档位与各开关即时生效；④ Android 窄屏全屏页与 macOS 弹窗两形态都在（弹窗壳混排期 Material）。
- 提交：1 个（文件域集中，settings_dialog 壳不在此步换）。

### 3.7 环 10 换弹窗（映射表）

实际调用点核实（RESEARCH 计数为子串口径，此处为调用点口径）：

| 现形态 | 调用点（文件:行） | Prism 对应物 |
|---|---|---|
| showDialog 确认 ×4 | storage_path_row.dart:83,142,169,194（存储迁移进度/失败/完成确认） | `showFloatingDialog` + `AlertDialog`（进度弹窗用 `LinearProgressIndicator(value:)`，非 dismissible 用参数控制）；迁移完成「立即重启」主操作用 FilledButton |
| showDialog 确认 ×1 | sort_page.dart:216（彻底删除二次确认） | `showFloatingDialog` + `AlertDialog`；危险按钮 `style` 传 dangerInk 前景色（**不用** `destructive: true`，库 iOS 红，UI.md §2.2a） |
| showDialog 确认 ×1 | llm_providers_section.dart:103（删除供应商） | `showFloatingDialog` + `AlertDialog`；危险按钮同上 |
| showDialog 确认 ×1 | summary_page.dart:902（重新生成覆盖确认）、927（飞书链接展示） | `showFloatingDialog` + `AlertDialog`；链接弹窗内 SelectableText 保留（Prism `SelectableText`） |
| showDialog 大弹窗 ×1 | settings_dialog.dart:32（960×640 双栏） | `showFormSheet`（宽屏居中表单卡，UI.md §4.6） |
| showDialog 日历 ×1 | calendar_panel.dart:25 | `showFormSheet` 或 `showFloatingDialog` 内装自绘日历（宽屏表单卡形态） |
| showDialog 输入 ×1 | settings_widgets.dart:403（文本输入弹窗） | `InputDialog`（controls 索引有）或 showFloatingDialog+TextField |
| SnackBar ×3 调用点 | storage_path_row.dart:219、settings_page.dart:107、summary_page.dart:938 | `BannerHost` + `BannerHostState` + `BannerLevel`（**成功/处理中一律 info 中性级**，禁用 success/warning 库绿库橙；失败=error；顶部出现、stackedBanners 控制堆叠、同文案同级别自动合并；UI.md §2.2a） |
| CircularProgressIndicator ×20 | 全 lib/ui（RESEARCH 子串口径；app.dart 1、model_setup_panel 1、search 2、segment_detail 1、llm_providers 2、settings_dialog 1、settings_page 1、sort 2、summary 4、clip_card 4、today 1） | `ActivityIndicator(size:, semanticLabel:)`（semanticLabel 必填）；页面首载 `ActivityIndicator.page()`；顶栏细进度 `LoadingBar(active:)`；骨架 `SkeletonText/SkeletonPill` |
| LinearProgressIndicator ×3 | model_setup_panel、storage_path_row、sort_page | `prism.LinearProgressIndicator(value: / null)` |
| Tooltip ×6 调用点 | segment_detail 2、calendar_panel 1、clip_card 2、today_page 1 | `prism.Tooltip` / `HoverTooltip`（桌面悬停、移动长按） |
| Material Switch ×11 | 设置/搜索/总结页等 | `prism.Switch`（semanticLabel 必填） |
| Material Badge 1 处 + 自绘徽章 8 处引用 | adaptive_scaffold 计数角标；Protocol/Live/Status/Triage Badge | 计数角标 glyph 叠自绘小角标；语义徽章 MetaChip/TonalChip（UI.md §4.8） |
| DropdownButtonFormField ×1 | settings_sections.dart | PopupAnchor+PopupMenu 自组（环 9 已换） |

- 验收：① 全部弹窗为 Prism 形态；② 逐个弹窗盯动画最后一帧（M7：闪烁/外框消失 → 记录 → 局部 `LiquidGlassScope(enabled: false)` 兜底）；③ Banner 顶部出现、多条可堆叠；④ textScaler 2.0 每个弹窗不溢出。
- 提交：建议 3 个小提交（确认弹窗 / Banner 与 SnackBar / 加载指示与 Tooltip），可独立 revert。

### 3.8 环 11 迁子页

- 涉及：`pages/segment/segment_detail_page.dart`、`models/models_page.dart`、`models/model_setup_panel.dart`、`models/model_setup_controller.dart`（控制器非 UI，不动）。
- 映射要点：模型下载清单 SplitRow → ListRow 插槽（文件名左、状态右）；`_EnvChip` 自绘 → MetaChip/TonalChip（blocked/处理中语义显式传青灰或 dangerInk，**不走** ColorSchemeExtension）；下载进度 LinearProgress → `prism.LinearProgressIndicator(value:)`；EchoStepper 保留自绘换 token（outline/onSurfaceVariant）；片段详情页 Slider（定位）→ `prism.Slider(divisions:)`；播放/操作排 → `TonalButtonGroup`。
- 验收：① 两子页为 Prism；② 列表进子页是 Prism 卡片转场（CardPageRoute）；③ 模型下载清单逐文件状态实时更新、断点续传不受影响；④ textScaler 2.0 不溢出。
- 提交：2 个小提交（segment_detail / models 各一，models 涉及文件域大）。

### 3.9 环 12 迁 HUD

- 涉及：`ui/hud/hud_sub_app.dart`（MaterialApp → PrismApp，**子 engine 独立装配全套 delegates**）、`ui/hud/live_hud.dart`（控件换 Prism）、`hud_window_bridge.dart`（变体推送语义随主题退役调整，见下）。
- 注意点：
  - delegates 全套：`AppLocalizations.delegate + AppUiLocalizations.delegate + GlobalWidgetsLocalizations.delegate`（HUD 树为 Prism 后无 Material 组件；GlobalMaterialLocalizations 可不注册——若 LiveHud 内还有 Material 依赖点则保留到清零，实现时核对）。
  - 主题：`PrismApp(theme: EchoPrismTheme.dark(), darkTheme: 同, themeMode: dark)`（HUD 永远暗色）；`liquidGlass: prism.LiquidGlassQuality.standard`（**固定 standard，不跟主窗设置档位**——独立 engine 读不到 glassModeProvider；悬浮块 = `LiquidGlass` + regular 档玻璃 pane，替代自绘描边块；透明窗采不到壁纸、无真模糊，见 DESIGN §5.2）。
  - 置顶开关（2026-11-24 新增）：状态行最右 pin 图标（默认置顶、点击切换、会话内保持）；`hud_window_protocol.dart` 加 `setAlwaysOnTop`（bool）方法常量，bridge 走与 startDrag 同款的私有通道 `today_echo/hud_window`，原生 `MainFlutterWindow.swift` handler 改 `NSWindow.level`（floating ↔ normal）——只动 level，透明/边框/collectionBehavior/尺寸/位置一行不动。
  - 透明窗口机制（AGENTS.md 踩坑记录）**一律不动**：一次创建 + show/hide 复用、startDrag 通道、performDrag、FlutterViewController.backgroundColor 清黑、`isMovableByWindowBackground` 不开——只换 UI 树。
  - `themeVariant` 推送：环 3 起主窗不再有变体（拍板 3 全删）→ bridge 的变体流语义消失。处置：保留 bridge 通道（协议不动，避免动窗口机制），主窗侧不再推送新值（或推送固定值）；HUD 端主题固定暗色 Prism，不再消费变体流。
  - textScale：HUD 跟随系统或主窗偏好，不单独接设置（UI 走查口径：与主窗一致即可，实现时定）。
- 验收：① 录制中 HUD 照常浮出、实时字幕与计时正常；② 整窗可拖、tap 不误触；③ show/hide 复用不重建、无句柄泄漏；④ 透明窗口无黑底；⑤ 玻璃 pane 在透明窗上的观感与可读性（真机）；⑥ 置顶开关切换 `NSWindow.level`（真机）。
- 提交：1 个。

### 3.10 环 13 清零（里程碑二）

- 内容（PRODUCT）：31 文件 material import 归零、GlobalMaterialLocalizations 移除、MaterialLocalizations 引用归零（calendar_panel 已提前处理）、go_router 残留归零、`split_row.dart` 删除（5 文件 24 处已在环 5–11 逐个退役）、混排期 Material 主题桥删除。
- grep 口径：`apps/today_echo` 内 `package:flutter/material.dart` import（31 文件）、`MaterialLocalizations`、`go_router` 三项归零；packages 七包非 UI 层个别引用按 TECH 口径不在此列（环 13 只验 apps）。
- 验收：grep 归零 + 全部页面/弹窗/子页/HUD 走查 + 九包测试全绿。

---

## 4. 数据流与模块边界

### 4.1 文字模块图

```
run_app.dart / main_demo.dart
  └─ ProviderScope(overrides: 契约 provider)          ← bootstrap 装配，packages 七包零改动
       └─ TodayEchoApp (app.dart)
            └─ PrismApp                                 ← 环 3 换根
                 ├─ theme/darkTheme ← EchoPrismTheme (theme.dart)
                 ├─ localizationsDelegates ← AppLocalizations + AppUiLocalizations + GlobalWidgets (+GlobalMaterial 过渡期)
                 ├─ textScale ← uiTextScaleProvider      (§2.6)
                 ├─ liquidGlass ← glassModeProvider       (§2.6)
                 ├─ builder → AppViewScope(ViewScope 840 断点, windowControls)
                 └─ home:
                      ├─ loading/error → Prism 占位页
                      ├─ onboarding → OnboardingPage（混排期 Material）
                      └─ PrismShell (adaptive 壳重写)
                           ├─ 桌面: NavigationSidebar (840+)  / 移动: NavigationDock (浮动玻璃)
                           ├─ IndexedStack(5 Tab) ← currentTabIndexProvider
                           │    └─ 各页 ConsumerWidget → ref.watch(契约 provider) → echo_core 契约 → packages 实现
                           └─ 子页: Navigator.push(CardPageRoute) → SegmentDetail / ModelsPage
                 └─ 弹层: showFloatingDialog / showFormSheet / BannerHost (环 10)

HUD 子 engine (desktop_multi_window)
  └─ runHudSubApp → ProviderScope(bridge overrides) → PrismApp(暗色, 无玻璃) → LiveHud
```

### 4.2 数据流

- 页面 → Riverpod provider（语义不动）→ echo_core 契约 → packages 实现；UI 不直接写业务逻辑（身份卡约定）。
- 新状态面（仅 UI 层新增）：`currentTabIndexProvider`（导航）、`glassModeProvider` / `uiTextScaleProvider`（外观偏好，落盘 `config/ui_prefs.json`）；均为 Notifier，无跨包契约。
- 模块边界：迁移只动 apps/today_echo 的 UI 层与路由/主题/本地化装配；`lib/services/**`、`bootstrap/**` 仅按 §2.6 指定的偏好持久化一处触碰（先报总指挥批准该目录级改动）。

---

## 5. 风险与兜底（M1–M12 逐条技术兜底）

| 编号 | 风险 | 技术兜底（实现侧） |
|---|---|---|
| M1 | 设备不支持玻璃 shader / shader 加载失败 | 库内自动降级「只磨砂不折射」，无代码；环 10 弹窗步与设置页玻璃档位走查确认降级观感；shader 失败进程内永久跳过属库行为，接受 |
| M2 | Android Adreno Vulkan 崩溃（FlClash #2961 同类） | 双端默认 standard（拍板 2）但**设置里有「玻璃档位」三档可关**（环 9 落地 = 用户自救通道）；Android 真机走查专项（玻璃开启下稳定性）；若崩溃复现 → 引导改回关并记录 issue 上游（#2961 跟踪） |
| M3 | HUD 子窗玻璃采不到桌面壁纸 | 2026-11-24 起 HUD 用 Prism 玻璃质感（固定 standard，`LiquidGlassStyle.regular` pane）——无真模糊，壁纸经半透明 tint 透出，可读性以玻璃 tint 为准；真机走查验证（DESIGN §5.2） |
| M4 | 迁移中途回退 / 某块后主链路断 | 每块一提交可独立 revert（环 3 拆 3 提交、环 10 拆 3 提交）；混排期壳 Prism + 未迁移页 Material（+ Material 主题桥）可正常渲染；回退该块即回旧形态 |
| M5 | gpt_markdown 落 Material 回落主题（紫色 M3） | 显式 `GptMarkdownTheme` 包 `GptMarkdown`，`GptMarkdownThemeData(brightness, 配色字段)` 逐项接 Prism ColorScheme 与 AppTextStyle；验收明暗两套无紫色回落；**不许带紫上线**（PRODUCT 环 7 硬要求） |
| M6 | 下拉选择、徽章无现成组件 | 下拉 = PopupAnchor+PopupMenu 自组（settings_sections 1 处）；计数角标 = glyph 叠自绘小角标；语义徽章 = MetaChip/TonalChip（StatusBadge/TriageBadge 对外 API 不变内实现重写，页面零改动） |
| M7 | 玻璃/弹层动画收尾闪烁或外框消失（#3077/#3080） | 环 10 逐个弹窗盯最后一帧；处置顺序：记录（弹层/明暗/档位）→ 该弹层局部 `LiquidGlassScope(enabled: false)` 兜底 → 不带闪烁合并；用户侧可调低玻璃档位自救 |
| M8 | textScaler 2.0 第三方组件溢出/挤压 | 每块验收必跑 textScaler 2.0（沿用 helpers 的 pumpPage + textScaler 2.0 测试壳）；排查步骤：① 该块跑 text_scale 测试 → 定位溢出组件；② 自查布局（ListRow trailing 保半行、SegmentedControl 省略、弹窗按钮横转纵）→ 库内缺陷记 issue 并本地绕过（限高/换组件），**不许带溢出合并** |
| M9 | prism_ui 0.1.x API 变动 | 锁 `6c47901` 不自动升级；任何升级单独提交、单独验收（analyze+测试+走查）；FlClash 指针移动作信号（RESEARCH：3.5 周一次）；升级前先读对应组件条目核对参数 |
| M10 | go_router 退役后路由/深链行为变化 | 本机应用无 URL/深链（RESEARCH 核实），无外部入口依赖；全部到达路径走查（Tab 切换 + 子页 push + 弹窗内跳子页）；router_test 改为导航状态测试 |
| M11 | 日历字符串清零死角 | calendar_panel 4 处 MaterialLocalizations 用点在环 5 提前换 ARB/intl（不在清零步突击）；清零 grep 归零硬门槛 + 日历中英两套各验一次 |
| M12 | 明暗切换丢主题 / 旧 EchoPalette 残留 | 页面取色统一走新 Prism 主题通道；混排期 Material 页由 Material 主题桥（§2.3.1）保底；每块验收明暗各跑一遍；清零 grep `context.echo` / `EchoPalette` 归零 |

### 5.1 追加风险（本轮特有，非 PRODUCT 表内）

| 风险 | 兜底 |
|---|---|
| Material 组件在 PrismApp（WidgetsApp 底座）下无 Material Theme 祖先会断言 | 环 3 起壳层对未迁移 Tab 内容包 Material 主题桥（§2.3.1），清零步删；桥不做运行时切换，不构成双主题并行 |
| 9 个文件 go_router 改点 + 3 个测试文件同时改，改错面大 | 环 3 拆 3 提交（依赖/壳层+导航/测试）；每提交 analyze 零告警再进下一提交 |
| AppLocalizations 生成物（`app_localizations*.dart`）含 Material 委托常量，清零时需确认不手改生成物 | 委托列表在 app.dart 显式写（不引用生成的 localizationsDelegates 常量），清零只改 app.dart 与 hud_sub_app.dart；生成物由 gen-l10n 重建，不改手 |
| textScale 与系统 textScaler 叠加行为（应用级 × 系统级） | 拍板 4 验收要求最坏组合（应用最大档 × textScaler 2.0）跑一遍；min/max 钳制先按 0.85/1.6 走查校准；叠加语义实现时读 PrismApp 源码 `_TextScale` 确认（skill 参考 app.dart） |

---

## 6. 测试策略

### 6.1 现有测试（apps/today_echo/test/ 47 个 dart 文件）影响面

| 类别 | 文件 | 处置 |
|---|---|---|
| 测试壳（helpers.dart） | helpers.dart | **重写**：`pumpPage`/`pumpPageNoSettle` 的 `MaterialApp` 包装 → `PrismApp` 包装（theme=EchoPrismTheme.light、delegates 全套含 AppUiLocalizations、builder 内 AppViewScope 840、textScaler 2.0 测试用 `MediaQuery` 或 PrismApp textScale 参数）；`pumpApp` 保持 TodayEchoApp（内部已是 PrismApp） |
| 路由测试 | router_test.dart | **改写为导航状态测试**：Tab 切换、子页 push/pop、`?t=` 解析改测构造参数直传（SegmentDetailPage initialSeek） |
| 主题测试 | theme_test.dart | 改测 EchoPrismTheme：蓝 seed 精确色（亮 0xFF3B82F6 / 暗 0xFF458AFE）、语义色走页面显式通道（success=青瓷、warning=青灰、destructive）、scaffold 背景、ColorStyle.tinted、moon 族不存在 |
| 壳/断点 | adaptive_test.dart | 改测 Prism 壳：桌面侧栏形态（840+）、窄屏 dock/回退栏、windowControls、计数角标 |
| 页面测试（Material pump） | today/sort/summary/search/settings/settings_dialog/storage_path_row/llm_providers/segment_detail/models/onboarding/recording_status_card/clip_card/calendar/speaker_timeline/head_layout/widgets/l10n 等 | 随对应环（5–12）逐块改 pump 壳 + 断言微调（finders 大多不变；Material 特有 finder 如 `find.byType(Switch)` 改 `prism.Switch` 或加前缀）；**混排期 Material 页面测试仍需 Material 主题桥**，清零步后统一摘 |
| SplitRow 测试 | split_row_test.dart | 随 SplitRow 退役删除（环 5–11 内），ListRow 插槽行为由页面测试覆盖 |
| textScale 测试 | text_scale_test.dart | 保留 + 扩展：应用级 textScale 档位 × 系统 textScaler 2.0 最坏组合；壳/弹窗/设置逐块覆盖 |
| HUD 测试 | test/hud/live_hud_test.dart、hud_window_root_test.dart | 环 12 改 Prism 包装（delegates 全套、暗色主题）；2026-11-24 补玻璃 pane 与置顶通道（`setAlwaysOnTop` bool 载荷）用例；透明窗口机制测试不动 |
| integration_test | app_smoke_test / all_pages_screenshot / models_screenshot | 随环更新截图基准；app_smoke 走真实装配不受影响 |

### 6.2 新增测试

| 测试 | 内容 | 落点 |
|---|---|---|
| AppUiLocalizations | 20 条 getter 中英两套非空、delegate isSupported/load/shouldReload | `test/l10n_test.dart` 扩展或新文件 |
| 根切换冒烟 | PrismApp 三态（loading/onboarding/主壳）可渲染、5 Tab 切换保状态、子页 push/pop | 新 `test/app_shell_test.dart`（替代 router_test 主体） |
| 外观偏好 provider | glassMode 默认 standard、三档映射到 liquidGlass 参数、textScale null/档位、持久化读写 | 新 `test/ui_prefs_test.dart`（临时目录注入 dataRoot） |

### 6.3 纪律

- 每块提交内必须：`dart analyze` 零告警 + `flutter test`（apps 包）绿 + 该块页面测试随块更新。
- 验收口径固定为：textScaler 2.0、明暗各一遍、玻璃三档（真机/走查）、清零 grep 三项归零。

---

## 7. 需要总指挥决定的问题

1. **「Material 主题桥」作为混排期底座**（§2.3.1）：保留旧 Material ThemeData 构建函数只喂未迁移页，清零步删。这与「不做双主题并行」不冲突（不做运行时切换），请确认此过渡底座可接受。
2. **偏好持久化目录级触碰**（§2.6）：`config/ui_prefs.json` 读写需要触碰 `lib/services/` 或 bootstrap 装配一处（读 dataRoot）。按 TEAM 卡，services/bootstrap 改动需 TECH 明确指定——请确认落点（推荐 app 层 `lib/services/ui_prefs.dart` + 从装配处传入路径）。
3. **windowControls 占位数值**（§2.5）：macOS 主窗红绿灯占位的具体 Size 需按 FlClash `window.dart` 常量核对；HUD 恒 `Size.zero`。实现时若 FlClash 口径与本窗布局不符，报总指挥定夺。
4. **环 12 HUD 的 GlobalMaterialLocalizations 是否注册**：HUD 树全 Prism 后理论上不需要；若 LiveHud 混排期残留 Material 组件则保留到清零。实现时核对后决定，无需阻塞。
5. **环 3 依赖提交与 go_router 删除的先后**：推荐同一环两个小提交（先加 prism_ui 跑通编译，再删 go_router 改 9 文件）；若总指挥希望依赖与退役严格分离（环 2 只加不删），则环 3 第一个提交即含 go_router 删除。

---

## 8. 不做什么（本方案不触碰）

- 不改 packages 七包；不新增第三方依赖（prism_ui 外零新增；偏好持久化用 dart:io + 现有路径能力）。
- 不保留 go_router、不做双主题并行、不做 URL 深链。
- 不重排信息架构；不迁移 onboarding 页的流程语义（只换皮，环 5–12 内随对应块处理其页面换皮——onboarding 页本身在环 5 前的混排期保留 Material，清零步前择机换 Prism，见环 13 前置条件）。
- 不修 prism_ui 上游源码（GPL 边界，RESEARCH §6）；库内缺陷记 issue + 本地绕过。


