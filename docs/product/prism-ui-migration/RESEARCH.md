# 调研：今日回响界面全量迁移到 Prism UI（chen08209/prism_ui）
日期：2026-11-23
查询工具：GitHub API（curl）、网页抓取（Flutter 官方文档、pub.dev）、ego-browser（Google/Bing 搜索 + 官方文档逐页核对）。ego-browser 可用，本轮实际用了浏览器搜索。

---

## 结论（先看这里）

- **推荐做法**：走「**根节点一次性切换 + 页面分块渐进**」路线——先把主窗根节点换成 `PrismApp` 并重写壳层（侧栏/底栏）与主题层，然后按 Tab 分块迁移 5 个主页面，再迁弹窗体系与 HUD 子窗，最后清零 Material 依赖。依赖以 git 引入，**ref 建议 `6c47901`**（FlClash 当前锁定的提交，与本地 `.agents/skills/prism-ui` 技能文档基线一致）；迁移稳定后再评估升到 v0.1.3 tag（`7831ade3`），**不建议跟 main**（每日提交、0.1.x 未定 API）。理由：单人项目无法承受大爆炸带来的长时间「编译不过」状态；FlClash 自己就是整壳替换的先例且明确拒绝双 UI 并存（见 issue 2796）；双主题并行等于每个页面维护两套实现。
- **最值得借鉴的 3 点**（全部来自 FlClash 实装）：
  1. **根节点装配参数全套**：`PrismApp` 上挂 `localizationsDelegates`（App 委托 + UiLocalizations 委托 + GlobalWidgetsLocalizations）、`theme/darkTheme` 从 Riverpod 读、`textScale` 显式传、`liquidGlass` 做成三档设置（none/standard/ultra，FlClash 默认关）、`stackedBanners`/`bannerTopInset` 按移动视图切换（`lib/application.dart`）。
  2. **UiLocalizations 映射自有 ARB**：写一个 `AppUiLocalizations implements UiLocalizations` 把包内 20 条内置文案接到自己的 AppLocalizations，不另建翻译文件（`lib/common/app_localizations.dart`）。
  3. **AppViewScope 喂断点**：用 `LayoutBuilder` 量窗口尺寸写进 Riverpod（viewSizeProvider），再由 `AppViewScope` 统一构造 `ViewScope(size, isMobile, windowControls)`，macOS 还把标题栏红绿灯占位（windowControls）喂进去（`lib/manager/theme_manager.dart`）。
- **要避开的坑**：
  1. **go_router 与 PrismApp 不兼容，要最早决策**。`PrismApp` 基于 `WidgetsApp`，构造参数只有 `home`/`onGenerateRoute`/`navigatorKey`，**没有 routerConfig**（源码核实）；FlClash 根本不用 go_router，用的是 Prism 原生导航（`HomeRoute` + Riverpod 状态切页）。today_echo 有 9 个文件引用 go_router、`MaterialApp.router` + `StatefulShellRoute`——建议退役 go_router 换 Prism 导航（URL/深链对本机应用价值为零）。
  2. **Material 同名类冲突**：`Switch`/`AppBar`/`ThemeData`/`Slider`/`Tooltip`/`TextField` 等与 Material 同名，混用期必须加 `prism.` 前缀或 `hide/show`（README 明确警告）。
  3. **玻璃动效瑕疵与低端 Android GPU**：FlClash 开着液态玻璃有菜单展开瞬间闪烁（#3077）、收起缺过渡（#3080）的未修 bug；Android 有 Adreno Vulkan 原生崩溃（#2961，作者称 3.50 换后端待验证）。玻璃默认关、macOS 默认开，做成设置项。
  4. **textScaler 2.0 是最高风险验收项**：第三方设计系统的大字号长尾问题在 shadcn/forui 的 issue 里反复出现（见痛点 3），today_echo 现有验收口径就是 textScaler 2.0 不溢出，必须每个迁移块跑一遍。

---

## 一、Prism UI 本体：版本、许可、健康度

| 事实 | 内容 | 来源 |
|---|---|---|
| 仓库 | chen08209/prism_ui，GPL-3.0，48 stars，创建于 2026-11-01，最近推送 2026-11-22（每日有提交，非常活跃但很年轻） | https://api.github.com/repos/chen08209/prism_ui （2026-11-23 查） |
| 版本 | pub.dev 已发 0.1.3；tag：v0.1.1=dc4cf7dd、v0.1.2=b26c013c、v0.1.3=7831ade3 | https://github.com/chen08209/prism_ui/blob/HEAD/CHANGELOG.md ；https://api.github.com/repos/chen08209/prism_ui/tags |
| FlClash 锁定 | FlClash 以 git submodule 引入（branch=main），当前指针停在 `6c47901`（0.1.2 时代提交）；FlClash 要求 Flutter ≥3.50.0 | https://github.com/chen08209/FlClash/blob/main/.gitmodules ；https://github.com/chen08209/FlClash/blob/main/pubspec.yaml |
| SDK 要求 | Dart ≥3.10.0 <4.0.0，Flutter ≥3.47.0；依赖仅 collection、freezed_annotation、path_parsing（无网络/无遥测/无原生代码，隐私零新增）；内置 shader 资产 liquid_glass.frag、ink_sparkle.frag | https://github.com/chen08209/prism_ui/blob/HEAD/pubspec.yaml |
| 定位 | 「无 Material 或 Cupertino 底座的 iOS 风格组件库，液态玻璃、连续圆角、四种色彩风格（vivid/tinted/soft/monochrome）」 | https://github.com/chen08209/prism_ui （README） |
| 已知 issue | GitHub 上搜索 prism_ui 仓库 issue 总数 **0**（无人报或未开放）——真实问题信号都在 FlClash 的 issue 区（见第五节） | https://api.github.com/search/issues?q=repo:chen08209/prism_ui （2026-11-23 查） |
| 与 Flutter 3.50 的关系 | Flutter 3.50 起框架内 Material/Cupertino 库**正式弃用**（解耦为 material_ui/cupertino_ui 包），「style-neutral core 让自建设计系统更容易」是官方给的理由——prism_ui 正是这波解耦后出现的第三方设计系统；框架内 material.dart 在 3.50 仍可用，迁移期不受阻断 | https://docs.flutter.dev/release/breaking-changes/material-ui-and-cupertino-ui |
| 3.47.9 编译失败确认 | 本地技能文档记录：Flutter 3.47.9 缺 `ScrollCacheExtent` 导出导致 prism_ui 编译失败，3.50.0 验证可编译——与 ENV.md 记录一致 | 项目文件 `.agents/skills/prism-ui/references/quick-start.md` |

**PrismApp 与 MaterialApp 的差异**（源码核实，`lib/app.dart`）：
- 底座是 `WidgetsApp` 而非 MaterialApp；默认页面路由是 Prism 的 `CardPageRoute`；内置 ThemeCrossFade（主题切换淡入淡出）、BannerHost（轻提示宿主）、LiquidGlassHost/LiquidGlassScope（玻璃宿主）、BaseScrollBehavior、_TextScale（应用级文字缩放，带 min/max）。
- 构造参数：`navigatorKey`、`home`、`onGenerateRoute`、`onNavigationNotification`、`builder`、`theme/darkTheme/themeMode`、`locale/localizationsDelegates/supportedLocales`、`textScale/minTextScale/maxTextScale`、`liquidGlass`（null=关；standard/ultra）、`emojiFont`、`stackedBanners`、`bannerTopInset`、`remoteFocus`、`floatingKeyboard`。**没有 routerConfig**——go_router 无法直接接入。
- Prism 的 `ThemeData` 是自己的类（colorScheme、platform、fontFamily、visualDensity、tapTargetSize、scaffoldBackgroundColor、elevatedColorScheme 等），配色入口是 `ColorScheme.fromSeed(seedColor, style: ColorStyle)`；语义色带 success/warning。
- `localizationsDelegates` 必须注册应用实现的 `UiLocalizations` 委托（20 条内置文案：back/cancel/clearSearch/close/copy/cut/dialog/hidePassword/more/noSearchResults/paste/reset/select/search/selectAll/showLess/showMore/showPassword/sort/submit，锁定 ref 源码核实），否则依赖它的控件断言失败（`lib/l10n.dart`）。

---

## 二、组件覆盖度对照 today_echo（缺口清单）★

对照组件索引（`.agents/skills/prism-ui/references/components.md`，约 400 条目）与 today_echo 现有 UI（`apps/today_echo/lib/ui/` 42 个 dart 文件；grep 计数 2026-11-23 查）。

**覆盖良好（有直接对应物）**：

| today_echo 现有形态 | 现状 | prism_ui 对应物 |
|---|---|---|
| Android 底部导航 | Material NavigationBar ×1 | `NavigationBar`（固定底栏）/ `NavigationDock`（浮动玻璃 dock），FlClash 两种都接 |
| 桌面侧栏（840 断点，自绘行式） | adaptive_scaffold.dart | `NavigationSidebar` + `SidebarDestination`（可收缩图标条/展开列表） |
| 行式列表/片段卡片 | 自绘行 + 15 处 Chip | `ListRow`、`DecorationListItem`、`generateSection/generateGroup`、`SliverPrismList`（估算行高懒加载）、`KeyedAnimatedList` |
| 左右分置行 | 自绘 SplitRow（为绕 Wrap 坑） | `ListRow` 的 title/trailing 插槽天然左右分置，SplitRow 大部分可退役 |
| 卡片/表面 | Material Card ×N | `Card`、`CardSurface`、`Surface` + `SurfaceLevel` 层级 |
| 文本输入/搜索 | 18 处 TextField | `TextField`/`TextFormField`/`InputDecorator`/`SearchField`/`SecretTextFormField` |
| 开关/滑条 | 11 处 Switch、1 处 Slider | `Switch`、`Slider`、`SegmentedControl`（归置页 Tab 行也可换它） |
| 弹窗 | 15 处 showDialog（含 960×640 双栏设置弹窗、日历弹窗） | `AlertDialog`/`showFloatingDialog`；宽屏大弹窗走 `FormSheetRoute`/`showFormSheet`（宽屏居中表单卡） |
| 轻提示 | 14 处 SnackBar | Banner 体系（`BannerHost` + `stackedBanners` + `bannerTopInset`，命令式接口 BannerHostState） |
| 加载指示 | 20 处 CircularProgressIndicator、3 处 Linear | `ActivityIndicator`、`LinearProgressIndicator`、`LoadingBar`、`SkeletonText/Pill` |
| 提示气泡 | 6 处 Tooltip | `Tooltip`、`HoverTooltip`、`TooltipText` |
| 明暗主题切换 | MaterialApp.themeMode | `PrismApp.themeMode` + 内置 ThemeCrossFade |

**缺口清单（prism_ui 索引里没有对应物，需决策）**：

| 缺口 | 现状 | 建议处置 |
|---|---|---|
| **下拉选择** | settings_sections.dart 1 处 DropdownButtonFormField（飞书接收目标 open_id/user_id/chat_id/email 共 4 个选项） | 索引无 Dropdown/Select/Picker。用 `PopupMenu` 锚定按钮自组（FlClash 同款做法：PreviewChoiceGroup 自己拼）；或 `InputDialog` |
| **徽章 Badge** | 9 处 Material Badge 引用（实际导航计数角标 1 处在 adaptive_scaffold，其余为 ProtocolBadge/LiveBadge/StatusBadge/TriageBadge 自绘徽章，语义见 UI.md §4.8） | 索引无 Badge。导航计数：glyph 上叠自绘小角标（工作量极小）；语义徽章：`Chip`/`MetaChip`/`TonalChip` |
| **日历面板** | calendar_panel.dart 自绘月历 Grid（不依赖 Material DatePicker，只借 MaterialLocalizations 取星期缩写/月年格式，4 处用点） | prism_ui 无日历组件。**保留自绘**，重贴 Prism token；星期/月名改走自有 ARB 字符串或 `intl DateFormat`，实现 MaterialLocalizations 零依赖 |
| **实时波形图** | live_waveform.dart 自绘 CustomPaint（48 柱电平） | 无波形组件（有 `LineChart` 折线图，形态不符）。**保留自绘** |
| **说话人时间轴** | speaker_timeline.dart 自绘 | 无。**保留自绘** |
| **Markdown 渲染** | gpt_markdown ^1.3.4（BSD-3） | prism_ui 无 Markdown。**保留外库**：Prism 树下没有 Material Theme 祖先，gpt_markdown 会落到 Material 回落主题，必须用它的样式表机制显式配色。注意 1.4.1（2026-11 发布）依赖已改为 material_ui 包（pub.dev 核实）；当前锁的 1.3.4 依赖未逐项核实 |
| **图标** | lucide_icons_flutter，55 个不同图标 | Prism `Glyphs` 仅 ~20 个基础符号（back/chevron/close/check/search/copy 等）。**保留 lucide**（应用内容图标与库内部图标分两轨）；Prism 控件自带的 glyph（如侧栏收缩动画 `Glyphs.sidebar`）随组件走 |
| **步进器** | 自绘 EchoStepper（+/- 调数值） | 无。**保留自绘**，换 Prism token |
| **路由体系（架构级缺口）** | go_router 18：MaterialApp.router + StatefulShellRoute（5 Tab indexedStack）+ 9 文件引用 | `PrismApp` 无 routerConfig；FlClash 不用 go_router，用 Prism 原生导航（`HomeRoute` 起 CardPageRoute 栈 + Riverpod 状态切页 + `BaseNavigator`/`SheetPagesNavigator`）。**建议退役 go_router**；保留则要 `Router` widget 直挂 + `CustomTransitionPage` 全覆盖转场，工作量相近且失去 Prism 卡片转场，不推荐 |

**总体判断**：现成方案能直接满足终点的绝大部分——导航、列表、表单、弹窗、轻提示、加载、明暗主题全覆盖且形态对齐；真缺口集中在 5 个「保留自绘/保留外库」项（日历、波形、时间轴、Markdown、图标）和 2 个「小自组」项（下拉、徽章），外加 1 个架构级决策（路由）。需要自绘的总量可控，且日历/波形/时间轴本来就是自绘，只需换 token。

---

## 三、FlClash 参考实现（接入文件逐条）★

| 接线点 | FlClash 做法 | 文件/来源 |
|---|---|---|
| 依赖 | `prism_ui: path: plugins/prism_ui`（submodule 指针 6c47901）；Flutter ≥3.50.0 | https://github.com/chen08209/FlClash/blob/main/pubspec.yaml |
| 根节点 | `runApp(UncontrolledProviderScope(container, Application()))` → `Application.build` 里返回 `PrismApp(...)` | https://github.com/chen08209/FlClash/blob/main/lib/main.dart ；https://github.com/chen08209/FlClash/blob/main/lib/application.dart |
| PrismApp 全参数 | `navigatorKey: globalState.navigatorKey`、`onNavigationNotification: (_) => true`、`localizationsDelegates: [appLocalizationsDelegate, AppUiLocalizations.delegate, GlobalWidgetsLocalizations.delegate]`、`theme/darkTheme: watchAppTheme(ref, brightness)`、`themeMode`、`textScale + min/max`、`liquidGlass: switch(设置)`、`emojiFont: (family: twEmoji, pattern: emojiPattern)`、`stackedBanners: !isMobileView`、`bannerTopInset: overlayTopOffsetProvider`、`onGenerateRoute: (settings) => HomeRoute(settings, builder: KeyboardInsetHold(child))` | 同上 application.dart（192 行起） |
| 主题注入 | Riverpod `genColorSchemeProvider`：seed 色 + ColorStyle 生成，64 条 LRU 缓存；`watchAppTheme` 按亮暗出 Prism ThemeData | https://github.com/chen08209/FlClash/blob/main/lib/providers/state/theme.dart |
| ViewScope 断点 | `ThemeManager` 内 `LayoutBuilder` 量窗口 → 写 `viewSizeProvider`；`AppViewScope` 消费 provider 构造 `ViewScope(size, isMobile, windowControls)`；isMobile 由 `getViewMode(viewWidth)` 派生（keepAlive riverpod）；macOS 标题栏控制键占位走 `windowControlsOverPage(isMacOS, version, isMobileView)` | https://github.com/chen08209/FlClash/blob/main/lib/manager/theme_manager.dart ；https://github.com/chen08209/FlClash/blob/main/lib/providers/app.dart （310 行 isMobileView） |
| UiLocalizations | `AppUiLocalizations implements UiLocalizations` 把 20 条 getter 映射到自家 AppLocalizations；delegate 用 SynchronousFuture | https://github.com/chen08209/FlClash/blob/main/lib/common/app_localizations.dart |
| 导航 | 不用 go_router：providers 管当前页（currentPageLabelProvider），`HomePage` 里按 isMobile 分支渲染 `NavigationDock`（浮动）/`NavigationBar`（固定）或桌面 `NavigationSidebar`；页面入栈走 Prism 卡片路由 | https://github.com/chen08209/FlClash/blob/main/lib/pages/home.dart |
| 桌面窗控 | 桌面套 `WindowHeaderContainer`（自绘标题栏），`ViewScope.windowControls` 告诉页面红绿灯占多大 | theme_manager.dart + lib/common/window.dart |
| 玻璃设置 | `LiquidGlassMode` none/standard/ultra 三档进设置页，**默认 none**（@Default 注解核实）；仅质量差异映射 `LiquidGlassQuality` | https://github.com/chen08209/FlClash/blob/main/lib/models/config.dart （502 行）；https://github.com/chen08209/FlClash/blob/main/lib/views/theme.dart |
| 玻璃开关下子树 | 主题页预览小屏也传 liquidGlass，证明开关是全局参数级而非页内组件 | lib/views/theme.dart |

---

## 四、迁移路线推荐（大爆炸 vs 分块渐进 vs 双主题并行）★

**推荐：根节点一次性切换 + 页面分块渐进（混合式）**，分 9 步：

1. Flutter 3.50.0 基线：全量 `dart analyze` + 各包 `flutter test`，确认 3.50 无 API 破坏（STATE.md 已列）。
2. 引入依赖：git url + `ref: 6c47901`（与 FlClash 指针、本地技能文档对齐）。
3. **根节点切换（第一个里程碑）**：主窗 `MaterialApp.router` → `PrismApp`；本地化注册 AppLocalizations + 新写 AppUiLocalizations + GlobalWidgetsLocalizations（**过渡期保留 GlobalMaterialLocalizations**，让未迁移页面里的 Material 控件不断言）；壳层重写：adaptive_scaffold → Prism NavigationSidebar/NavigationBar 双形态；主题层 EchoTheme（443 行 Material ThemeData）重写为 Prism ThemeData + ColorScheme.fromSeed（琥珀做 seed、青瓷映射 success/warning 语义色）。此时 go_router 决策落定（建议退役）。
4. 按 Tab 分块迁移：今天 → 归置 → 总结 → 搜索 → 设置，每块一个小步提交，`dart analyze` 零告警 + `flutter test` 保持绿。
5. 弹窗体系替换：showDialog → AlertDialog/showFormSheet；SnackBar → Banner；同时替换 20 处加载指示与 14 处 SnackBar。
6. 子页（片段详情、本机语音模型）迁移。
7. HUD 子窗迁移：hud_sub_app 的 MaterialApp → PrismApp（独立 engine 各自带全）；**HUD 玻璃默认关**（透明窗口采不到桌面壁纸，见第五节）。
8. **清零**：删 material.dart imports（31 文件）、GlobalMaterialLocalizations、MaterialLocalizations 4 处用点（日历字符串进 ARB/intl）、go_router；`grep material` 归零验证。
9. DESIGN.md 重写追平（用户已拍板「液态玻璃替代灯下誊写」为基调）。

**为什么不是大爆炸**：76 文件/2.5 万行同时改，单人项目会有长时间编译不过的黑暗期，违背「小步提交、main 只收验收过的合并」的项目习惯；分块让每步可验收、可回退。
**为什么不是双主题并行**：Prism/Material 同名类冲突（ThemeData/Switch/AppBar 等）会让适配层膨胀；每个页面两套实现=工作量翻倍；FlClash 先例是整壳替换且作者明确拒绝「保留旧 UI 选项」（issue 2796: "The new design is staying, and the earlier layout will not come back as an option"）。唯一用户是作者本人，过渡期「壳是 Prism、个别页面还 Material」的混排可接受。
**过渡桥事实**（支撑可行性）：Flutter 3.50 下框架内 material.dart 仍可用（已弃用未移除）；PrismApp 下未迁移的 Material 页面只要 localizations 里还有 GlobalMaterialLocalizations 就能正常渲染，两种页面切换的转场会不一致——这是混排期的已知观感代价，按块消失。

---

## 五、液态玻璃：平台兼容、性能、降级 ★

**机制**（源码 `lib/liquid_glass.dart` 核实）：折射效果靠打包的 fragment shader（liquid_glass.frag），**前提是宿主支持 Impeller 着色器滤镜**——运行时检查 `ui.ImageFilter.isShaderFilterSupported`，不支持或 shader 加载失败时降级为「只磨砂不折射」（frost but does not bend）；shader 加载失败在进程内永久标记不再重试；没有 `LiquidGlassHost` 时 pane 只显示 tint/霜化/边缘，不采后方内容；质量档 standard/ultra。

**平台底座**（Flutter 官方文档 https://docs.flutter.dev/perf/impeller ，2026-11-23 查）：
- **macOS：Impeller 自 Flutter 3.47 起默认启用**，Metal 后端；未来将移除退出开关。today_echo 在 3.50.0 上 macOS 默认就有 Impeller → 液态玻璃折射可用，无需配置。
- **Android：Impeller 默认启用于 API 29+**；更低版本或无 Vulkan 的设备自动回落 legacy OpenGL 渲染器（无感降级）。调试期可 `flutter run --no-enable-impeller`，发布期可在 AndroidManifest 关。注意：OpenGL 回落后端是否支持着色器滤镜由运行时 `isShaderFilterSupported` 判定，回落设备大概率走「只磨砂」降级。
- iOS：Impeller 唯一渲染引擎（today_echo 不涉及）。

**实测与社区反馈**（FlClash issue，全部 2026-11-23 查）：
- **macOS（M4，正常硬件）**：玻璃总体可用，但有动画收尾瞬间的毛玻璃闪烁 #3077（open）、菜单收起时玻璃外框缺过渡 #3080（open）——都是动画时序类小瑕疵，非阻断。
- **macOS Intel 老机型（hackintosh NVIDIA 卡 + OCLP）**：#3063 报 0.9.4 Metal 卡死启动（open）——极端环境，today_echo 是作者自己的 Mac，可自测排除。
- **Linux**：#2827 报 ultra 玻璃下首次切 tab 卡顿 ~5 秒（closed，作者部分修复）；#3084 报 Cinnamon 150% 缩放黑屏（open，Impeller/GTK 缩放问题）——Linux 不在 today_echo 范围，仅作参考。
- **Android**：#2961 报三星/Adreno GPU 上 Vulkan 原生崩溃 SIGABRT（open；作者答复 0.9.4 升 Flutter 3.50 换了 Vulkan 后端，待用户验证）——**这是 today_echo Android 侧最大兼容风险**；#3084 类 GPU 长尾问题也可能在 Android 出现。
- **默认态**：FlClash 把玻璃默认设为 none（`models/config.dart` @Default(LiquidGlassMode.none) 核实），玻璃是用户主动开启的增强项——**建议 today_echo 同策略：设置里三档（关/标准/超清），macOS 默认开标准档、Android 默认关**。
- **HUD 特殊限制**：`LiquidGlassHost` 只捕获 Flutter 场景内的内容；HUD 是透明无边框窗口，玻璃 pane 背后是透明 Scaffold → 采到的是「透明」，**折射不出桌面壁纸**。HUD 维持现状自绘描边块即可（AGENTS.md 记录 HUD 已是「一次创建+show/hide 复用」的独立子窗，PrismApp 在子 engine 内可用，无原生代码冲突）。

**性能结论**：玻璃的代价主要在 GPU 合成（每帧捕获+shader），桌面 Apple Silicon 无压力；低端 Android 是风险区，默认关 + 设置项可开，是社区验证过的稳妥形态。

---

## 六、GPL-3.0 对「仅 API 依赖」的实际约束边界 ★

**核实事实**：prism_ui LICENSE = GPL-3.0（https://api.github.com/repos/chen08209/prism_ui 的 license 字段 + 仓库 LICENSE 文件）；FlClash 自身也是 GPL-3.0。

**边界分析**（基于许可证文本的通行解读，非法律意见）：
- GPL-3.0 的义务在**「convey（分发）」**时触发。today_echo 目前不分发（唯一用户是作者本人，本机运行）→ **无论 API 依赖还是复制源码，现阶段都没有任何开源义务**。
- **仅 API 依赖**（pub git 依赖 + import）：将来若分发 App，GPL 视「编译进同一二进制」为组合作品（combined work）——需要按 GPL 提供对应来源（至少 prism_ui 部分 + 组合作品的构建说明），实践上通常意味着整个 App 以 GPL 兼容方式开源，除非能主张「mere aggregation」（独立程序聚合，对 UI 库基本主张不成立）。FSF 对链接问题的 FAQ：https://www.gnu.org/licenses/gpl-faq.html（通用参考）。
- **复制源码进自己仓库**（vendor/fork）：被复制的文件直接成为 prism_ui 的衍生作品，分发即需以 GPL 开源该部分（连带性强于 API 依赖）。**结论：保持 git 依赖、不改 prism_ui 源码**（恰好与用户已拍板的「git 方式引入」一致）——这条边界也写进了本地技能文档的许可提示。
- 若未来要闭源分发，出路：向作者请求商业/替代许可（chen08209 同时维护 FlClash，可联系）、App 改 GPL 开源、或届时换库。当前无此需求，记为风险备案。

---

## 同类与相邻产品

| 产品 | 怎么解决同一问题 | 做得好的地方 | 用户抱怨/问题 | 来源 |
|---|---|---|---|---|
| FlClash（chen08209/FlClash，64.9k stars，GPL-3.0） | prism_ui 的宿主与孵化场：0.9.x 把 Material 界面整体替换为 Prism 液态玻璃风格 | 全套接入模式可抄（见第三节）；0.9.4 升 Flutter 3.50 验证了玻璃在量产 App 的可行性 | 老用户强烈要求回退旧 UI 被拒（#2796）；玻璃动画瑕疵 #3077/#3080；Adreno Vulkan 崩溃 #2961 | https://github.com/chen08209/FlClash |
| material_ui / cupertino_ui（Flutter 官方解耦包） | 官方把 Material/Cupertino 从 SDK 拆成独立包，官方给的「自建设计系统更容易」路线图 | dart fix 自动迁移；MaterialUiCompatibilityBridge 兼容桥向下注入主题/本地化 | 桥解决不了**静态类型不匹配**：依赖在 API 签名里暴露框架内 ThemeData/ColorScheme 类型就必须改代码——对迁移的启示：跨界类型要早排查（today_echo 的 gpt_markdown 即此类） | https://docs.flutter.dev/release/breaking-changes/material-ui-and-cupertino-ui |
| flutter-shadcn-ui（nank1ro/flutter-shadcn-ui，2853 stars，MIT） | shadcn/ui 的 Flutter 移植，非 Material 非 Cupertino 的第三方设计系统 | MIT 无许可顾虑；组件多 | 语义/a11y 长尾：ShadInput 不暴露 enabled 语义（#679/#680）、Sonner toast 多行裁剪（#746）、时间选择器大字号自相挤压（#257） | https://github.com/nank1ro/flutter-shadcn-ui/issues |
| forui（duobaseio/forui，2448 stars） | 同类第三方设计系统 | 持续投入无障碍修复（#1128/#1181 已关） | 读屏焦点丢失（#1088 FSelect 弹层）、portal 关闭后语义节点残留（#854）、FButton semanticsLabel 吞子语义（#1248）、动画时长与系统「减少动态」冲突（#1223/#1224）——**第三方设计系统的通病样本** | https://github.com/duobaseio/forui/issues |

---

## 普通用户的痛点（迁移后交互退化最常见 3 个）

1. **「动效在收尾那一刻坏了」——玻璃/弹层动画瑕疵**。谁：开着液态玻璃的桌面用户；场景：打开/收起下拉菜单、弹出层的动画临界瞬间，毛玻璃闪烁或外框消失；为什么不满：玻璃捕获层与转场动画时序不同步，看起来「渲染出 bug」。FlClash 两个未修 open issue 实锤（#3077、#3080）。→ today_echo 的日历弹窗、设置弹窗、各类菜单都在 macOS 上会走到这条路径，走查时要专门盯「动画最后一帧」。
2. **「东西挪走了/会动了/想回去」——布局与习惯退化**。谁：用惯旧版的用户；场景：底部导航形态变化（FlClash 浮动 dock 的玻璃透镜会跟随手指移动，用户报「容易误触」#2509）、页面结构重排、紧凑布局消失（#2768）；为什么不满：肌肉记忆失效 + 误触。FlClash 收到多次「回退旧 UI」请求且拒绝（#2796），是全量迁移的最高频反弹。→ today_echo 唯一用户是作者，反弹可控，但 Android 底栏建议选**固定 NavigationBar（docked）贴近现状**，浮动 NavigationDock 留作可选；桌面侧栏行式结构保持。
3. **「字大了会破、读屏抓瞎、老机器发烫」——大字号/无障碍/弱 GPU 长尾**。谁：开特大字号或用读屏的用户、低端 Android 设备；场景：textScaler 2.0 时弹层/表单溢出（shadcn #257 同类）、控件语义缺失或吞子树（forui #1248/#1088/#854、shadcn #679）、ultra 玻璃卡顿（FlClash #2827）、Adreno Vulkan 崩溃（#2961）；为什么不满：第三方库视觉先行、语义与降级覆盖滞后。→ today_echo 的验收口径本来就是 textScaler 2.0 不溢出，迁移期间要**每个页面块都跑**这条口径，并把「减少动态效果」下玻璃与动效的表现列入走查。

---

## 风险：隐私、合规、平台限制、成本

- **隐私：无新增**。prism_ui 依赖仅 collection/freezed_annotation/path_parsing，无网络请求、无遥测、无原生代码（pubspec.yaml 核实）；文字不出设备的红线不受影响。
- **合规：GPL-3.0**——本机不分发无义务（第六节）；git 依赖不改源码是最稳姿势。gpt_markdown 是 BSD-3，无冲突。
- **平台限制**：Android Impeller/GPU 长尾（Adreno Vulkan 崩溃未证实修复）；玻璃降级路径存在但「只磨砂不折射」的观感差异要在走查中确认可接受；HUD 玻璃采不到桌面壁纸（架构限制，非 bug）。
- **成本**：prism_ui 创建仅 3 周（2026-11-01）、48 stars、0.1.x 未到 1.0、单人维护（作者同时维护 FlClash）——**API 变动风险高**，锁定 commit + 每次升级单独提交评估；FlClash 3.5 周才挪一次 submodule 指针，说明锁定策略可行。
- **工作量**：42 个 UI 文件 + 443 行主题层重写 + go_router 退役 + 31 文件 material import 清零；分块路线下单块规模小（每 Tab 一批文件），全程无外部阻塞。

---

## 建议新增的环节（用户没提、但通往终点需要）

| 环节 | 为什么需要 | 依据 |
|---|---|---|
| **迁移前建「Prism 验收样张页」**：把全部形态（列表/表单/下拉/弹窗/徽章/日历/波形/玻璃 on-off）放进一个演示页 | 迁移中每块都能对着同一套样张跑 textScaler 2.0、明暗、玻璃开关走查，避免每页各自踩一遍 | 验收口径现状（AGENTS.md textScaler 2.0）+ 痛点 3 |
| **UiLocalizations 20 条文案进 ARB 清单**（中英两份） | 不注册 UiLocalizations 委托，弹层关闭/搜索/复制等包内文案直接断言崩溃；FlClash 的映射写法可抄 | prism_ui lib/l10n.dart + FlClash app_localizations.dart |
| **玻璃做成设置项（关/标准/超清），macOS 默认标准、Android 默认关** | 社区验证过的稳妥形态；给低端 Android 一条退路；动画瑕疵（#3077）存在时用户可自行关 | FlClash LiquidGlassMode 默认 none + issue 2961 |
| **go_router 去留决策前置到根节点切换步** | 它决定壳层怎么写、StatefulShellRoute 怎么拆，拖到页面迁移期会返工 | PrismApp 无 routerConfig（源码）+ FlClash 无 go_router |
| **日历字符串（星期缩写/月年格式）进自有 ARB 或 intl** | 现有 4 处 MaterialLocalizations 用点是「Material 依赖清零」的死角，提前建清单 | calendar_panel.dart 源码注释自述 |
| **gpt_markdown 显式配色接线** | Prism 树下无 Material Theme，Markdown 会落 Material 回落主题（紫色 M3 观感），必须走其样式表机制显式配色 | pub.dev gpt_markdown 1.4.1 README（theme-aware、样式表） |

---

## 未查到 / 不确定

- prism_ui 仓库自身 issue：搜索总数 0——可能无人报 bug 或 issue 区未启用；**FlClash issue 区是唯一真实问题信号源**。
- gpt_markdown 当前锁定版 1.3.4 的依赖树未逐项核实（已核实 1.4.1 依赖 material_ui 包，2026-11-23 pub.dev）。
- today_echo macOS 原生菜单栏/Cmd 快捷键对 Material 的隐性依赖：仓库未见 macOS 菜单代码，未做专项排查，实现阶段确认。
- Android 非 Adreno 低端机（如 Mali/PowerVR）上 prism_ui 玻璃的实测帧率：未查到社区基准数据；PowerVR B 系的 Impeller 视觉异常在 Flutter 3.47.3 修复过（flutter/181315，CHANGELOG）。
- prism_ui 是否有 GitHub 之外的官方文档站：未查到（README + 本地技能文档是全部资料）。
- FlClash submodule 指针未来多久跟进 main：无公开承诺；.gitmodules branch=main 意味着会跟进，节奏未知。

## 实现备注（技术细节）

- PrismApp 参数快照（lib/app.dart 核实）：`navigatorKey/home/onGenerateRoute/onNavigationNotification/builder/title/theme/darkTheme/themeMode/locale/localizationsDelegates/supportedLocales/textScale/minTextScale/maxTextScale/liquidGlass/emojiFont/stackedBanners/bannerTopInset/remoteFocus/floatingKeyboard/debugShowCheckedModeBanner`。
- ViewScope（lib/view_scope.dart 核实）：InheritedModel 四个 aspect——size/isMobile/windowControls/listInsets，可独立订阅（updateShouldNotifyDependent）；断点值（如 600/840）由**应用自己定**，FlClash 用 getViewMode(viewWidth)，README 示例用 600。
- 玻璃降级链（lib/liquid_glass.dart 核实）：`isShaderFilterSupported=false` 或 shader 加载失败 → 只霜化不折射；加载失败进程内永久跳过（_failed 标记）；无 Host 时 pane 无背景采样。
- FlClash 玻璃配置默认值：`@Default(LiquidGlassMode.none)`（lib/models/config.dart 502 行）。
- FlClash 玻璃只在 floating 底栏下有完整折射（注释：「docked bar stays a fill, over the list page」）——today_echo Android 已拍板浮动 NavigationDock（玻璃 dock），固定底栏仅作回退形态。
- today_echo 侧 grep 计数（2026-11-23，子串出现次数）：showDialog×15、TextField×18、Switch×11、SnackBar×14、CircularProgressIndicator×20、Chip(×20 全仓（lib/ui 内 15 处，其余为 l10n 生成物与 platform 探测，含 FilterChip/SuggestionChip 等调用点）、Badge×9（导航计数角标仅 adaptive_scaffold 1 处真 Material Badge，其余为 ProtocolBadge/LiveBadge/StatusBadge/TriageBadge 自绘徽章）、Tooltip×8（`Tooltip(` 6 处）、MaterialLocalizations×4 用点（calendar_panel.dart：narrowWeekdays/firstDayOfWeekIndex/formatMonthYear/currentDateLabel）、DropdownButtonFormField×1、Slider×1、SelectableText×1、PopupMenuButton×1；go_router 引用 9 个 lib 文件（另有测试文件引用）；lib/ui 下 dart 文件 42 个；lucide 不同图标 55 个。
- 关键文件落点：`apps/today_echo/lib/ui/app.dart`（根节点）、`lib/ui/theme/theme.dart`（443 行主题）、`lib/ui/adaptive/adaptive_scaffold.dart`（壳）、`lib/ui/router.dart`（go_router）、`lib/ui/hud/hud_sub_app.dart`（HUD 根）、`lib/ui/pages/today/calendar_panel.dart`（日历+MaterialLocalizations）、`lib/ui/pages/settings/settings_sections.dart`（下拉）。

## 2026-11-24 变更注记（第 2 轮）

- 本文「HUD 玻璃默认关 / HUD 维持现状自绘描边块」等下结论仅反映调研当时状态；2026-11-24 起 HUD 改用 Prism 玻璃 pane（固定 standard，透明窗无真模糊），并新增置顶开关。其余调研结论（组件映射、选型理由）仍有效。
