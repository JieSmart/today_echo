# Design — 今日回响（Prism 液态玻璃）

本文档从已落地代码反推本应用的视觉设计系统。所有 token 与规则均可在代码中找到出处；视觉基调为 **Prism 液态玻璃**（2026-11-23 用户拍板，prism-ui-migration 轮），组件一律用 prism_ui（git 引入，锁 ref `6c47901`），组件行为以 `.agents/skills/prism-ui/references/` 对应条目为准；本文只定「用什么、什么参数、什么边界」，组件级规范权威来源是迁移轮 UI.md（`docs/product/prism-ui-migration/UI.md`）。旧「灯下誊写 / 月浸靛青」Material 主题已按拍板 3 全删，本文不再描述。

> 交互行为基准仍是 `docs/今日回响 产品设计原型/`（可交互 HTML 原型），但该原型的视觉语言已被 Prism 液态玻璃取代，只取行为不取色（§8.1）。

---

## 1. 设计理念

- **液态玻璃、蓝信号、安静表面**：玻璃质感由 Prism 体系提供；色彩仍然是「是状态不是装饰」——蓝只出现在录制与主动操作上，青瓷只出现在监听与确认上，其余界面保持中性。
- **大胆只花在一处**：玻璃只给「浮起来的东西」（浮动 dock、弹窗、菜单、Banner、浮动 sheet），页面固定表面一律不玻璃——玻璃越少，玻璃越值钱（`theme.dart` / UI.md §1）。
- **为什么适合这个产品**：全天录音工具的界面大部分时间是「背景存在」，玻璃的透明感让内容层始终可读；而蓝录制点、青瓷监听态这些高频状态信号在玻璃上反而更醒目（2026-11-23 用户拍板，不再做方向选择）。
- **名字的意象**：「今日回响」——一天的声音在夜里回响成文字；这一意象由暖纸/夜墨底色与总结正文的衬线「誊写」质感承载（`EchoColors.paper/night`、Noto Serif SC），不做整页换肤（旧「回响 · 极光」皮肤与「月浸靛青」变体均已删除）。

---

## 2. 色彩系统

唯一定义处：`apps/today_echo/lib/ui/theme/theme.dart` 的 `EchoColors`（色值）与 `EchoPrismTheme`（Prism ThemeData 组装）。页面取色只走 `prism.ColorScheme.of(context)` 与 §2.3 语义色通道，**没有 ThemeExtension token 通道**（`EchoPalette` / `context.echo` 已随旧主题整体删除）。

### 2.1 主题接线（EchoPrismTheme）

```dart
prism.ThemeData(
  colorScheme: prism.ColorScheme.fromSeed(
    seedColor: EchoColors.seed,        // 蓝 0xFF3B82F6（2026-11-24 换蓝）
    brightness: <light|dark>,
    style: prism.ColorStyle.tinted,    // 首选；走查偏艳则回退 soft（一次只改这一个参数）
  ),
  scaffoldBackgroundColor: <亮 0xFFF1EEE8 / 暗 0xFF0D1015>,  // paper / night
  fontFamilyFallback: prism.appFontFamilyFallback(...),      // 中日韩回退链
)
```

- **ColorStyle 选 `tinted`**：`vivid` 对蓝太艳（违背「色彩是状态不是装饰」），`monochrome` 丢掉蓝辨识度，`soft` 会把蓝洗淡；`tinted` 保留较鲜明主色同时压住饱和度。
- **密度与触控**：桌面默认 `compact` + `shrinkWrap`，Android 默认 `standard` + `padded`（Prism ThemeData 平台默认）；可点击区域 ≥44×44（`kMinInteractiveDimension`）。
- **明暗**：`PrismApp` 同时注册 `theme: EchoPrismTheme.light()` 与 `darkTheme: EchoPrismTheme.dark()`，`themeMode` 跟随系统（默认 `ThemeMode.system`，Prism 自带 ThemeCrossFade 淡入淡出）；App 内不提供手动亮暗开关。HUD 子窗永远暗色（§4.10 HUD）。
- **语义色不做主题级覆盖**：`ColorScheme` 无 success/warning/destructive 可写字段，`ColorSchemeExtension` 的这三个是只读 getter 且值库内固定（success=绿 0xFF4CAF50 系、warning=橙 0xFFFF9800 系、destructive=iOS 红）——青瓷/青灰/dangerInk 全部以**页面显式色**表达（§2.3）。

### 2.2 品牌 / 状态色（亮暗通用，明暗配对）

| Token | 值 | 用途 |
|---|---|---|
| `EchoColors.seed`（蓝） | `#3B82F6` | `ColorScheme.fromSeed` 的种子色 = 交互主色：选中态、链接、开关、搜索命中高亮、主按钮。**只做交互态与录制/主动，不做装饰** |
| `EchoColors.recording`（蓝） | `#3B82F6` | 录制 · 主动操作：录制点、波形、计时、待确认徽标（与 seed 同值，语义分列） |
| `EchoColors.recordingDeep` | `#2F6BD8` | 蓝深一档（按下态、呼吸点；自绘处显式用） |
| `EchoColors.recordingInk` | `#1D4ED8` | 蓝的亮色文本档（亮色暖纸底上蓝仅 3.2:1，文本/徽标用这一档，对 paper 5.8:1） |
| `EchoColors.recordingInkDark` | `#60A5FA` | 蓝的暗色表面文本档（换蓝复检 P2 新增：暗色 TextButton 落点是弹窗 block / 卡片 card 表面，recording 本色对 card 0x22262F 仅 4.12:1、block 0x2F323C 仅 3.48:1；本档对 card 5.96:1、block 5.03:1 ≥4.5:1。「对夜墨底 5.2:1 / 图标墨黑底 4.7:1」只适用 scaffold 夜墨与菜单栏图标两个固定表面，不是按钮落点基准） |
| `EchoColors.recordingOn` | `#FFFFFF` | 蓝实心底上的文字（对 0xFF3B82F6 3.7:1，AA-large 达标；正文级蓝底建议用 recordingDeep 实心底，白字 5.0:1；主按钮经 ButtonTheme.filled 注入 recordingDeep 底 + 本档白字——标签 15px w600 属正文级，onPrimary 默认白字不达 AA） |
| `EchoColors.jade`（青瓷） | `#8FBBA9` | 监听 · 确认 · 成功（唯一豁免的绿色系，2026-10-14 用户裁决保留） |
| `EchoColors.jadeDeep` | `#477462` | 青瓷的亮色文本/描边档（对 paper 4.6:1） |
| `EchoColors.slate`（青灰） | `#97A1B2` | 处理中（产品没有「黄色警告」语义） |
| `EchoColors.slateInk` | `#626C7D` | 青灰的亮色文本档（4.6:1） |
| `EchoColors.danger`（红） | `#B58585` | 最近删除 / 危险（暗色档） |
| `EchoColors.dangerInk` | `#945151` | 危险色的亮色文本档（5.1:1） |
| `EchoColors.paper` | `#F1EEE8` | 亮色暖纸底（`scaffoldBackgroundColor`） |
| `EchoColors.night` | `#0D1015` | 暗色夜墨底（`scaffoldBackgroundColor`） |
| `EchoColors.speakerPalette` | 五色 | 说话人标签循环色（`.spk1–.spk5`：`#9FB4C7/#A9C4B4/#C9B48A/#B7A9C7/#C7A9A9`），低饱和不抢状态色，集中一处定义 |

> 旧的 `error 0xFFB3261E`、`moon*` 全族（17 色）、`line/lineSoft/hairline`、`surfaceDark/sidebarDark/panel`、`inkBlock`、`paper*/night*` 文字档 token 已随 Material 主题退役：error 角色由 fromSeed 自带；分层由 Prism `SurfaceLevel`（page→card→block→inset）接管；描边由 outline/outlineVariant 角色接管；文字档由 onSurface/onSurfaceVariant 接管；「录音中墨黑块」由暗色 scheme 的 card 表面层级承接（§4.10 录音状态卡）。

### 2.3 语义色通道（页面显式，2026-11-23 定夺）

| 语义 | 色值（亮/暗） | 表达通道 | 禁止 |
|---|---|---|---|
| 蓝：录制与主动（主色） | 0xFF3B82F6 / 暗色走 fromSeed 派生（0xFF458AFE） | primary 族（fromSeed）+ 自绘处显式 | 映射 warning（库橙） |
| 青瓷：监听/确认/成功 | 0xFF8FBBA9 / 0xFF477462 | **TonalChip/状态卡/自绘件显式传色**；成功提示走 Banner info 级（中性） | 映射 success（库绿）；BannerLevel.success（绿） |
| 青灰：处理中 | 0xFF97A1B2 / 0xFF626C7D | TonalChip/内联状态显式传色 | 映射 warning（库橙）；BannerLevel.warning |
| 危险：最近删除/彻底删除/失败 | 0xFF945151 / 0xFFB58585 | 按钮 `style` 传 dangerInk 前景色；徽章显式传色 | `AlertDialog(destructive: true)`（库 iOS 红） |

组件级落实（源码 6c47901 核对）：

- `TonalChip`：`color`/`foregroundColor` 为必填参数——语义徽章直接传青瓷/青灰/危险色值（§4.8）。
- `TextButton`/`FilledButton`：支持 `style`（ButtonStyle）覆盖前景色——危险动作用 style 传 dangerInk，不用库红。
- `BannerHost.show()`：只接受 `BannerLevel`，颜色库内固定。**成功/处理中轻提示一律 `BannerLevel.info`（中性无填充）**，语义靠文案/图标；`error` 级保留（错误红符合既有语义）。
- 走查验收硬项：**界面不许出现库默认绿/橙**（successContainer/warningContainer 的绿 0xFF4CAF50 系、橙 0xFFFF9800 系），发现即按语义色通道修正。

### 2.4 用色规则

1. **蓝 = 录制与主动操作**：录制点、波形、计时、主按钮、待确认徽标。监听中/暂停/停止一律回到 `onSurfaceVariant` 灰（`recording_status_card.dart` 的 phase→色 switch）。
2. **蓝 = 交互选中态**：选中、开关 on 态、滑块/进度、命中高亮都落在 primary 族（fromSeed 蓝派生，暗色本色 / 亮色由 fromSeed 按亮度适配）。
3. **绿色仅限青瓷一族**：`jade`/`jadeDeep` 只用于监听·确认·成功语义；其他任何场景不引入绿色（2026-10-14 用户裁决豁免青瓷）。
4. **无多色渐变**：进度条、按钮、文字不用渐变；进度强调从头到尾单一蓝（下载进度条填充 = primary）。
5. **不硬编码散落的 hex**：页面取色走 `ColorScheme` 语义角色（`surface`/`onSurfaceVariant`/`outlineVariant`/`primaryContainer`…）与 `EchoColors` 常量；裸 `Color(0x…)` 只允许出现在例外里——说话人五色、自绘件深/亮档（如深底上的白）、§2.3 显式色通道，且集中在各自定义处（文件级命名常量 + 注释，如 segment_detail 的 `_transparent`）。
6. **亮色用 Ink 档**：主色/暗色族状态色直接上暖纸底对比度不足（蓝 0xFF3B82F6 仅 3.2:1，青瓷/青灰/红 1.8–2.7:1），亮色取 `recordingInk`/`jadeDeep`/`slateInk`/`dangerInk`（均 ≥4.5:1）。
7. **明暗配对取档**：danger/dangerInk、jade/jadeDeep、slate/slateInk 按亮度取档——暗色用本色、亮色用深档（`_dangerButtonStyle` / `_jadeButtonStyle` 等）。
8. **界面不许出现库默认绿/橙/iOS 红**（§2.3 验收硬项）。

### 2.5 字体（`EchoFonts`）与文字层级

- 唯一定义处：`theme.dart` 的 `EchoFonts`；资产注册在 `apps/today_echo/pubspec.yaml`（`assets/fonts/`，Noto Serif SC 已子集化）。
- **界面主字体**：跟随系统（Prism 默认，无衬线体系），不再全站衬线。
- **`Noto Serif SC`（衬线）**：只保留两处——页面大标题（各页页头 22px w600）与总结 Markdown 正文；页面级显式 `TextStyle(fontFamily: 'NotoSerifSC', fontFamilyFallback: ['Songti SC', 'serif'])`，**不进 Prism ThemeData**（AppTextStyle 是无衬线体系，混入会破坏层级一致性）。品牌区产品名沿用衬线记忆（侧栏 15px w600，走查校准）。
- **`JetBrains Mono`（等宽）**：计时、时间戳、数字读数（连续天数、存储用量、百分比、下载计数）。同样页面级显式样式。
- **文字层级**：一律用 `prism.AppTextStyle`（display/largeTitle/title1/pageTitle/title2/title3/headline/body/callout/subheadline/footnote/caption1/caption2），不再自造字号。页面标题对应 pageTitle 语义（实现为衬线显式样式），行标题 `body`（强调字重），元数据 `caption1`。
- **圆角**：用 Prism `AppCorner` 常量（none/xs/sm/md/lg/xl/xxl/alert/full；卡片默认中等圆角，弹窗 `alert`）。旧 14px 卡片圆角不再手写。
- 所有取用处一律带 `fontFamilyFallback`（`serifFallback`/`monoFallback`），字体未注册时回退系统字体。

### 2.6 应用图标（2026-11-24 换蓝后重生成，2026-11-19 设计定型）

「录音墨块」概念：墨黑圆角方块 + 居中五根蓝呼吸声纹，取自产品两个签名元素——录音状态卡的墨块（§4.10）与波形呼吸声纹（五根条高度 45/75/100/65/85%、宽 2 间距 2.5 比例）。

- 配色：底 `#1C1B18`（墨黑）、声纹 `#3B82F6`（蓝，对墨黑底约 4.7:1，16px 菜单栏尺寸可辨）。
- macOS（`AppIcon.appiconset`）：圆角方块（半径约 22.5% 边长）+ 透明四角，尺寸 16–1024 全套同名文件。
- Android（`mipmap-*dpi/ic_launcher.png`）：全出血方形，声纹居中在中心安全区内，圆形裁形不伤内容；48–192 五密度。
- 图标为生成产物（脚本渲染，4 倍超采样），修改设计需重生成全套，不手改单张 PNG。

---

## 3. 版式与布局

定义处：`apps/today_echo/lib/ui/widgets/page_layout.dart` 与 `apps/today_echo/lib/ui/adaptive/adaptive_scaffold.dart`、`app_view_scope.dart`。

### 3.1 断点与宽度

| 常量 | 值 | 含义 |
|---|---|---|
| `wideContentBreakpoint` / `isMobileViewProvider` | **840** | 进入宽屏版式的最小宽度（`isMobile = width < 840`）；`AppViewScope` 经 `prism.ViewScope` 发布：壳层（`adaptive_scaffold.dart`）读 `ViewScope.isMobileOf` 选侧栏/dock；页面的宽屏判断（`page_layout.dart` 的 `isWideContent`，today/summary/settings 三处消费点）仍用 `MediaQuery.sizeOf` 同一常量——行为等价，刻意保留（TECH §2.5 原方案「改读 ViewScope」未落地，2026-11-24 一致性核对裁定保留现状并修平本文） |
| `maxContentWidth` | **1120** | 页面内容最大宽度；更宽的屏幕两侧留白，阅读行宽不膨胀（`PageFrame` 居中限宽） |
| `pageGutter` | 24（宽屏）/ 16（窄屏） | `PagePadding` 统一水平留白 |
| `desktopWindowContentWidth/Height` | 1536 × 1050 | macOS 首次启动默认窗口内容尺寸（旧 1024×700 的窗口记忆由原生侧一次性迁移，`MainFlutterWindow.swift` 的 `migrateLegacyFrame`，Dart 侧镜像常量 `page_layout.dart`） |

### 3.2 宽屏骨架（≥ 840）

- **常驻侧栏 = `prism.NavigationSidebar`**（`adaptive_scaffold.dart`）：可收缩（展开 220px 标签列表 ↔ 收缩 48px 图标条，250ms / `prism.Easing.standard`，与库内 `_expandDuration` 对齐）；macOS 把红绿灯占位传 `windowControls`（`AppViewScope` 喂 `Size(70, 28)` 量级）。侧栏是固定表面，**不玻璃**。顶部是品牌区（`audioWaveform` 图标 + 衬线产品名 w600），下方 4 个 `SidebarDestination`（今天 / 归置 / 总结 / 搜索，Glyph + label），左下角常驻设置入口（`TextButton.icon`，图标 + 文字，点开设置弹窗；收缩态只留居中图标）——**与侧栏项同款几何**（水平 inset 12、图标 24、行高 40、圆角 10，对齐 sidebar.dart `_maxSideInset`/`_iconSize`/`_itemSize`/`_itemShape`，2026-11-25 用户反馈尺寸割裂后对齐）。底部隐私注记已删（2026-11-25 用户拍板：常驻辅助说明类文案全清，布局本身发挥解释作用；今天页底部隐私说明、归置/废纸篓 footer、总结页术语表说明同步删除，涉及 l10n 死键 `privacyNote`/`sidebarPrivacyNote`/`sortPendingNote`/`sortTrashNote`/`sumGlossaryNote`）。
- **计数角标**（§4.8）：归置 tab = 待确认数，总结 tab = 已确认段数（仅当天还没有总结时）；`SidebarDestination` 的 glyph 行右侧叠自绘小角标（dangerInk 底 + 白字，两位及以上显示「9+」，尺寸随 textScaler 不撑破导航项；位置按锁 ref 的 sidebar.dart 常量推算，升级 ref 前先核对）。
- **内容区单列**：与原型一致，宽屏内容区也是一列、限宽居中——
  - 今天页：内容 `maxWidth: 720`（`PageFrame`），页头一行（衬线日期 22px w600 + 日期切换小箭头 + 状态胶囊 + 总结按钮推到行尾；实现是 `FittedBox.scaleDown > ConstrainedBox(minWidth: 可用宽) > min Row(spaceBetween)`——1× 字号下缩放比为 1 日期不缩小，textScaler 2.0 时整行收缩不溢出；不要用定宽 `SizedBox`（恒定缩小）或 `Spacer`（FittedBox 子级无界约束断言））→ 副标题 → 连续记录行（仅今天、N>0 时，见 §4.10）→ 横幅 → 过滤胶囊 → 内联状态卡 → 时间线（`today_page.dart`）；
  - 搜索页：内容 `maxWidth: 720`，搜索框 → 「包含最近删除」开关行 → 建议行 / 结果列表（结果列表底部有「加载更多」分页脚，`search_page.dart`）；
  - 设置页（全屏形态）：两组分栏，左右各一个 `Expanded`，中缝 32px（`settings_page.dart` 的 `_SettingsColumns`），分栏之后是**通栏**的隐私分组；桌面宽屏（macOS ≥840）点侧栏左下角「设置」入口走弹窗（§4.10 设置弹窗），Android / 窄屏保持全屏 tab 页（dock 第 5 项）；
  - 首启引导 / 「设置 → 本机语音模型」页：内容 `maxWidth: 720` 限宽居中（`onboarding_page.dart`、`models_page.dart`；模型页为 `PrismScaffold` + `ScaffoldBar` + `AppBar`，跟随系统亮暗）。
- **阅读行宽**：Markdown 正文限制 680px 居中（`summary_page.dart` `_markdownHost`）；片段详情整页限宽 760px（`segment_detail_page.dart`）。

### 3.3 窄屏骨架（< 840）

- 底部 **`prism.NavigationDock`**（浮动玻璃 dock，2026-11-23 拍板 1）：5 个 `NavigationDockDestination`（glyph + 标签），正文底部避让用 `NavigationDock.insetOf(context)`；计数角标叠层按库内 `_dockLayout` 推算位置（§4.8）。**固定 `NavigationBar` 仅作 dock 异常时的回退**（不走默认形态），dock 误触列入 Android 专项观察项。
- 页面留白 16；窄屏整体可滚动（文字放大 200% 时状态栏与时间轴一起滚动不溢出，`today_page.dart` 注释）。

### 3.4 等宽数字（tabular figures）

所有会随时间/数值变化的数字一律加 `FontFeature.tabularFigures()`，避免跳动：

- 时间轴行的时钟列、录音中的大号计时（`today_page.dart` / `recording_status_card.dart`）；
- 设置页所有 trailing 数值（分钟数、时刻、保留天数、剩余空间）；
- 搜索结果命中句的时间戳与天组头（`search_page.dart`）；
- 今日页「连续记录 N 天」读数（`today_page.dart` `_StreakLine`）；
- 日历数字、周打点、模型体积/百分比、HUD 计时。

### 3.5 导航目标

导航目标：**桌面侧栏 4 个 Tab**（今天 / 归置 / 总结 / 搜索，`BranchIndex` 0–3）+ 左下角设置入口（直开设置弹窗，不占 Tab）；**窄屏 dock 5 项**（追加设置 = `BranchIndex.settings` 0–4，全屏设置页）。壳层导航结构图标用 Prism `Glyphs`（pin / sort / check / search / picker，20 个静态符号）；页面内容图标用 Lucide（55 个应用语义图标，`lucide_icons_flutter`）。每个图标按钮/导航图标都带 `semanticLabel` 或 tooltip。Tab 切换 = 写 `currentTabIndexProvider`（页面容器 `IndexedStack` 保各 Tab 的 State，等价旧路由 indexedStack 语义）；**无 URL 路由**（go_router 已退役，本机应用无深链需求）。

---

## 4. 组件语言

导入约定：`import 'package:prism_ui/prism_ui.dart' as prism;` + `import 'package:prism_ui/icons/icons.dart' as icons;`。与 Material 同名的控件（Switch/TextField/Slider/Chip/Checkbox…）一律 `prism.` 前缀。**Material 组件已清零**（环 13：31 文件 material import 归零），不再引回。

### 4.1 导航与页面到达

| 形态 | 组件 | 关键参数与约定 |
|---|---|---|
| 桌面侧栏（≥840px） | `prism.NavigationSidebar` | `destinations/selectedIndex/onSelected/expanded/onToggle`；4 个 destination（设置不占导航位，左下角独立入口直开弹窗）；macOS 传 `windowControls`；收缩态图标条 + 展开态标签列表；不玻璃（固定表面） |
| Android 底栏 | `prism.NavigationDock`（浮动玻璃 dock） | `NavigationDockDestination`（glyph + 标签）；正文底部避让 `NavigationDock.insetOf(context)`；浮动 dock 为默认形态（拍板 1），固定 `NavigationBar` 仅作异常回退 |
| 页面顶栏 | `prism.PrismScaffold` + `ScaffoldBar` 包 `AppBar` | AppBar 无独立表面；动作区用 `AppBarActionButton`；模型页/片段详情页用它 |
| 页面到达 | `CardPageRoute` 栈 | Prism 卡片转场：子页（片段详情 / 本机语音模型）`Navigator.push(CardPageRoute(...))`；弹窗内跳子页先 pop 再 push（弹窗压住子页的旧坑不重踩） |
| Tab 切换 | `currentTabIndexProvider` + `IndexedStack` | 总结页「去归置 / 回今天」、今天页「总结」按钮都写 provider 索引，不再有 URL |

### 4.2 行式列表（最高频形态）

- **分组区段**：`prism.generateSection(title:, items:, footer:, actions:)`——标题、行组、尾注一体；纯间距区段用 `ListSectionGap`。
- **标准行**：`prism.DecorationListItem(title:, subtitle:, leading:, trailing:, onPressed:, isSelected:)`——自带卡片、圆角、分隔线、按压联动；纯布局行用 `prism.ListRow`（`title` 必传，`ListRowAlignment.top` 用于多行侧内容）。
- **左右分置行**（旧 `SplitRow` 全部退役，5 文件 24 处消费点已逐个替换）：`ListRow` 的 `title` / `trailing` 插槽天然左右分置（设置行左标题右控件、下载清单左文件名右状态）。**不要再用 Wrap + spaceBetween 做左右分置**——那是旧坑（Wrap 的 spaceBetween 要求子级自然宽，子级一撑满宽就每次必折行），ListRow 从根上解决。
- **长列表**：`SliverPrismList` / `PrismListView`（估算行高懒加载）；增删动画用 `KeyedAnimatedList` / `AnimatedEntries`。
- **今天页时间线行**：`DecorationListItem` + trailing 放 `MetaChip`（时长）或状态徽章（§4.8）。

### 4.3 卡片与表面

- `prism.Card(onPressed:, isSelected:, isError:, inert:)`：可按压卡片（片段卡、录音状态卡）；纯展示卡 `onPressed` 省略。搜索结果卡 `inert: true`。
- 表面层级用 `SurfaceLevel`（page → card → block → inset），暗色逐级抬亮由体系管理；不要手动叠色。「描边块」语义保留：卡片/分组块 = surface 系表面 + `outlineVariant` 1px 描边 + `AppCorner` 圆角（设置分组 `SettingsSection`、录音状态卡平时态、播放器条、术语表块）。
- 空状态：`prism.NullStatus(illustration:, label:, description:, action:)` + `EmptyIllustration`（搜索无结果 `Illustration.search`、今天页无录音）。

### 4.4 表单与输入

| 形态 | 组件 | 约定 |
|---|---|---|
| 文本输入 | `prism.TextField` / `prism.TextFormField` | `prism.InputDecoration`（Prism 版，勿混 Material 版）；多行 maxLines、计数 maxLength |
| 搜索框 | `prism.SearchField` | 搜索页唯一入口（`fill: surfaceContainerLow`）；清除按钮本地化来自 UiLocalizations.clearSearch |
| 密码/密钥 | `prism.SecretTextFormField` | LLM key、飞书 Secret 输入（自带显隐切换） |
| 开关 | `prism.Switch(value:, onChanged:, semanticLabel:)` | 11 处 Material Switch 全换；**semanticLabel 必填**（读屏） |
| 滑条 | `prism.Slider(value:, min:, max:, divisions:, label:)` | 片段详情定位按秒吸附（`divisions`）；拖动出标签 |
| 分段控制 | `prism.SegmentedControl<T>(segments:, value:, onChanged:)` | 高度固定 44；总结页日/周切换、归置页 Tab 行（标签带计数）、设置玻璃档位三档、供应商协议二选一 |
| 复选 | `prism.Checkbox` | 含混合态；「包含最近删除」语义是布尔用 Switch |
| **下拉（自组）** | `prism.PopupAnchor` + `prism.PopupMenu` | 替换唯一一处 DropdownButtonFormField（飞书接收目标 4 选项 open_id/user_id/chat_id/email）+ 文字大小档位 + 模型指派选择器；行式锚点显示当前值 + `icons.Glyphs.caretDown`，菜单项 `PopupMenuItem(label:, checked:, onPressed:)`，分组用 `PopupMenuSection`。**锚点值文本用普通 Text + Flexible，不用 `PopupValueText`**——其内部 AnimatedSize 在窗口尺寸变化 / 减少动效零时长下触发库内 RenderAnimatedSize 断言（BACKLOG 环 9 P3，设置页已分叉） |
| 提示气泡 | `prism.Tooltip` / `HoverTooltip` / `TooltipText` | 桌面悬停、移动长按 |
| 步进器 | `EchoStepper`（保留自绘） | 设置行数值微调；描边/禁用态走 outline/onSurfaceVariant（UI.md §4.9） |

### 4.5 按钮

| 层级 | 组件 | 用途 |
|---|---|---|
| 主操作 | `prism.FilledButton` / `.icon` | 每屏至多一个：生成总结、确认删除的确认侧、模型下载/暂停/继续/重试 |
| 次级填充 | `prism.TonalButton(label:, glyph:, onPressed:)` | 行内/区块级动作：恢复、重新生成（重新生成现为 OutlinedButton.icon，BACKLOG P3 记录偏离待定） |
| 描边 | `prism.OutlinedButton` / `.icon` | 表单里的中性次级动作：搜索「加载更多」、「去配置/去调整」、倍速（组内） |
| 文字 | `prism.TextButton` / `.icon` | 弹窗取消侧、行尾链接式动作、「立即处理」、HUD/卡片「结束本段」 |
| 图标按钮 | `prism.IconButton` / `.filled` / `.filledTonal` | 工具栏动作、日期切换箭头、录音状态卡大开关（录音中底改白 12%）、播放/暂停 |
| 成组 | `prism.TonalButtonGroup` | 相邻小动作组合（片段详情页音源切换 + 倍速） |
| 危险 | FilledButton/TextButton + `style` 传 dangerInk 前景色 | 危险动作色走页面显式 dangerInk（亮 0xFF945151 / 暗 0xFFB58585，`_dangerButtonStyle` 明暗配对），**不用** `AlertDialog(destructive: true)`（库固定 iOS 红，§2.3） |

### 4.6 弹窗与弹层

| 场景 | 组件 | 约定 |
|---|---|---|
| 确认/输入弹窗（15 处 showDialog 换） | `prism.showFloatingDialog` + `prism.AlertDialog` | 最后一个 action 是主操作；危险确认按钮 `style` 传 dangerInk 显式色（§2.3）；弹窗自带 alert 玻璃样式；进度弹窗 `dismissible: false` + `LinearProgressIndicator` |
| 日历弹窗 | `prism.showFormSheet` | 宽屏居中表单卡 / 移动端底部 sheet，一个 API 两形态（日历面板保留自绘，§4.9） |
| **桌面设置双栏弹窗** | `prism.showFloatingDialog` + 自绘表面卡 | **不用 showFormSheet**——其宽屏 FormSheetRoute 硬限宽 440（锁 ref 源码核实），装不下 960 双栏；showFloatingDialog 的 child 不限宽，保双栏形态（动画同为 Prism alert 弹簧转场），详见 §4.10 |
| 轻提示（14 处 SnackBar 引用换） | `prism.BannerHost` + `BannerHostState` + `BannerLevel` | 顶部出现、`stackedBanners` 控制堆叠（桌面堆叠、移动单条）、同文案同级别自动合并（库行为）；**成功/处理中一律 `BannerLevel.info`（中性）**——`success`（库绿）/`warning`（库橙）禁用（§2.3）；失败 `error` 级保留 |
| 上下文菜单 | `prism.ContextMenuRegion` + `PopupMenu` | 长按/右键菜单 |
| 文本输入弹窗 | `prism.InputDialog`（showFloatingDialog 内） | 设置项文本输入 |

### 4.7 加载与骨架

| 场景 | 组件 |
|---|---|
| 行内/按钮内加载 | `prism.ActivityIndicator(size:, semanticLabel:)`（20 处 CircularProgressIndicator 全换，semanticLabel 必填；生成中按钮内 14px 细环） |
| 页面首载 | `prism.ActivityIndicator.page()` |
| 确定进度（下载、生成、迁移） | `prism.LinearProgressIndicator(value:)`；不确定态 `value: null`。下载进度填充固定主题主色蓝（「下载=主动」语义，走查确认观感后回填 UI.md §4.7 口径） |
| 顶栏细进度条 | `prism.LoadingBar(active:)`（不占布局，覆盖在内容上方） |
| 骨架占位 | `prism.SkeletonText` / `SkeletonPill`（列表首载占位优于转圈） |

### 4.8 徽章（自组，M6）

| 形态 | 组件 | 约定 |
|---|---|---|
| 元数据小标签 | `prism.MetaChip(label:)` | 非交互：时长、条数、日期 |
| 语义状态徽章 | `prism.TonalChip(label:, color:, foregroundColor:)` | **状态色语义的唯一下沉点（显式传色，§2.3）**：待确认=primary 族、处理中=青灰 0xFF97A1B2、已确认正事=青瓷 0xFF8FBBA9、最近删除=dangerInk 0xFF945151；色值显式传，**不取 ColorSchemeExtension**（success 库绿/warning 库橙/destructive iOS 红） |
| 可选/可删标签 | `prism.Chip(label:, selected:, onDeleted:)` | 过滤胶囊、建议词 |
| 导航计数角标 | glyph 上叠自绘小角标 | 归置=待确认、总结=已确认段数（当天无总结时）；dangerInk 底 + 白字，≥2 位显示「9+」，尺寸随 textScaler 不撑破导航项；侧栏/dock 位置按锁 ref 常量推算（M9 升级 ref 前核对） |
| 旧自绘徽章 | `StatusBadge` / `TriageBadge` 重写 | 内部改用 MetaChip/TonalChip 实现，对外 API 不变，页面迁移零改动 |

### 4.9 保留自绘与外库（换 Prism token，不换实现）

**自绘件**（prism_ui 无对应物，换 token 保留）：

| 自绘件 | 保留理由 | token 换法 |
|---|---|---|
| 日历面板（calendar_panel.dart） | 库内无日历组件 | 弹层 = `showFormSheet`；选中 = recordingDeep 实心 + recordingOn 白字、今天 = 亮色 recordingInk / 暗色 recording 细环 + 淡底、确认日 = jade 族（显式传色）、有录音的日子在数字下方打 3px 点、未来日期置灰禁用；星期缩写与月年标题走 intl DateFormat（`initializeDateFormatting` 显式加载，中英各验）；数字 tabular figures |
| 实时波形（live_waveform.dart） | 48 柱电平，无对应物 | 柱色 = 蓝族（录音中 = 录制档，暗色本色 / 亮色 Ink 档；监听中 = primary 族），静默柱 = onSurfaceVariant 淡化档；无人声保持 4% 低矮基线（让用户确认麦克风在工作） |
| 说话人时间轴（speaker_timeline.dart） | 无对应物 | 色带用 speakerPalette 五色（原样保留），播放头 = primary；文字用 AppTextStyle；不设说话人图例（真实数据下不可用，2026-10-23 走查裁决） |
| EchoStepper 步进器 | 无对应物 | 描边/禁用态走 outline/onSurfaceVariant |

**保留外库（显式接线）**：

- **gpt_markdown**：Prism 树下无 Material Theme 祖先，**必须用其样式表机制显式配色**（M5：`GptMarkdownTheme` + `GptMarkdownThemeData`，标题/正文/代码块/链接/引用/checkbox/table/alert 逐项接到 Prism ColorScheme 与 AppTextStyle），否则落紫色 M3 回落主题。正文衬线（Noto Serif SC + `height: 1.8`）+ 680px 限宽居中在这里落地；勾选 checkbox = 青瓷（确认语义）、alert tip = 青瓷 / note = 青灰 / important = primary / warning+caution = dangerInk（§2.3 纪律：不保留库默认 tip 绿 / warning 橙）；highlightColor 用 onSurfaceVariant 淡档（不落 M3 紫）。
- **lucide 图标**：55 个内容图标照用（应用语义图标）；Prism `Glyphs`（20 个静态符号）只用于库内控件自带符号与导航结构图标。两轨并存，不互译。

### 4.10 页面形态

#### 今天页（`today_page.dart`）

页头（衬线日期 22px w600 + `prism.IconButton` 前后箭头 + `prism.Tooltip` 包 `prism.PressSurface` 衬线日期锚点（点开日历，最小命中区 44×44）+ 状态胶囊 `_StatusPill`）→ 右端 `FilledButton`「总结今天」（历史日期 = 看/补生成那天的总结；点击切总结 Tab）→ 副标题（已确认/待确认计数）→ **连续记录行**（仅今天、N>0 时出现：`flame` 图标 + caption1 小字「连续记录 N 天」，全 `onSurfaceVariant` 近乎无彩——不是状态色，数字 tabular figures，textScaler 放大不溢出；N=0 返回 `SizedBox.shrink()` 不空占位）→ 暂停横幅（磁盘/权限/模型/其他分原因给不同标题与出口；`_WarnBanner` = primary 7% 淡底 + 35% 描边 + 图标 + `OutlinedButton` 出口）→ 过滤胶囊行（`prism.Chip` 四档：全部/已确认/待确认/最近删除 + 排序胶囊显示当前态「最近在前/最早在前」，点击翻转；时间线默认最近在前，LiveClip 永远置顶）→ 内联状态卡 → 时间线（`_TimelineTile` 系：56px 时钟列 + 时长 + 错误信息 + `TriageBadge`/`StatusBadge` + chevron）→ 底部隐私说明。宽屏内容 `maxWidth: 720` 居中。

**录音状态卡**（`recording_status_card.dart`）：

| 状态 | 容器 | 录制点（10px 圆） | 其他 |
|---|---|---|---|
| 录音中 | **墨黑块** = 暗色 scheme 的 `SurfaceLevel.card` 表面（亮暗两主题都取暗色档，inkBlock 语义不新造色值），无边框，`AppCorner.lg` | **蓝**（`scheme.primary`，呼吸） | 标题白 w600；右侧大号等宽计时（JetBrains Mono + tabular figures，24px）；波形白；大开关 `IconButton.filled`（深底白 12% + 白图标）；波形下方右对齐「结束本段」`TextButton.icon`（白 70%，Key `card-finish-segment`，与 HUD 的同名按钮对齐——HUD 侧按钮见下；收尾当前片段、不打断监听，与主窗大开关的「停止监听」分开） |
| 监听中 | scheme card 表面 + `outlineVariant` 描边 | 暖灰常亮（`onSurfaceVariant`） | 波形用 primary 族（亮色 Ink 档） |
| 已暂停 | 同上 | `outlineVariant` | 显示暂停原因（`onSurfaceVariant`） |
| 已停止 | 同上 | `outlineVariant` | — |

「结束本段」不放标题行——计时 + 按钮 + 开关是定宽集群，textScaler 2.0 + 360px 窄宽实测右溢出 118px（收紧间距/字号补不回），独立成行右对齐保住不溢出。后处理「还有 N 段待处理 + 立即处理」行（`onSurfaceVariant` + `TextButton`，忙碌时禁用）。

**片段卡 ClipCard / LiveClip**（`clip_card.dart` / `today_page.dart`）：

- 表面 = `SurfaceLevel.card` + `outlineVariant` 描边；头部按压 = `PressSurface`（tint）；时长 = `MetaChip`；状态徽章 = `TriageBadge`。
- 展开态：文字稿 + **说话人进度带就地播放**（`SpeakerTimeline`，点/拖任意位置从该时刻出声，播放头 = primary；`nowPlayingCardIdProvider` 单实例互斥——播另一张卡时前一张自动让位；收起卡片即暂停）+ 「回放」按钮进详情页（`CardPageRoute` 推 `SegmentDetailPage(recordingId)`）。
- 「重新转写」按钮（Key `retranscribe-clip`）：与「反悔/删除」并排；进行中禁用并换 12px `ActivityIndicator` + 文案「转写中…」；失败在按钮下方 `bodySmall` + danger 红字给出原因（`retranscribeFailed`），按钮随即恢复可再试；旧文字稿保留在卡上原位。
- LiveClip（录制中置顶卡）：primary 淡底 + 描边；等宽时钟（tabular，放大 200% 时先省略保行不溢出）+ `LiveBadge`（primary 13% 底 + 5px 点）→ 等宽计时 → 28px 波形 → 实时转写（最近 **6 行** `maxVisibleLines`；partial 行用正文色 + 末尾闪烁光标，定稿行 `onSurfaceVariant`；说话人标签 `speakerPalette` 循环，实时阶段一律「说话人 1」）→ 说明行。实时字幕未启用时说明行改补全指引（`liveTranscriptUnavailable`）。

#### 录制 HUD 小窗（`ui/hud/live_hud.dart` + `hud_sub_app.dart`，独立窗口形态）

开始监听后弹出的常驻迷你窗（300×250，desktop_multi_window 独立子窗；无边框、**窗口背景透明**、默认置顶（右上角图标可切换）、全屏应用之上可见；整窗可拖）。**视觉永远暗色**（子 engine 独立 `PrismApp`，`theme/darkTheme` 同用 `EchoPrismTheme.dark()` + `themeMode: dark`），玻璃固定 `standard` 档（不跟设置档位：子 engine 读不到主窗偏好，超清对 300px 小窗无收益）。**真玻璃 = 原生 `NSVisualEffectView` 垫层**（2026-11-25 拍板，`MainFlutterWindow.swift`）：Flutter 自绘 Metal 纹理没有 backdrop 采样通道——`LiquidGlassHost` 只能采 Flutter 场景内的内容，透明窗采不到桌面壁纸（M3 结论），且 PrismApp 的 `home` 路由（CardPageRoute）`settledFillOf => surface` 会铺满整窗一层不透明 Prism 表面色（RGB(17,19,26)，「矩形背景」的真根因，2026-11-25 像素实证）。落地：子窗原生侧在 Flutter view 底下垫 `NSVisualEffectView`（`hudWindow` 材质 + `behindWindow` + active，系统合成器实时采样窗口背后的桌面并模糊调色——Electron vibrancy 同款机制），窗口 appearance 锁 `darkAqua`（HUD 永远暗色），材质圆角 16 与 Dart 侧 `AppCorner.md` 对齐；Dart 侧改 `home: null` + `onGenerateRoute` 返回 `prism.HomeRoute`（`settledFillOf = Colors.transparent`，WidgetsApp 的 home 永远走内置 pageRouteBuilder，必须 home 置空），pane 换自绘 `DecoratedBox`：夜墨 `EchoColors.night` 纱 0.70 alpha（2026-11-25 用户定档）+ 1px `onSurface` 18% 描边 + 圆角——Flutter 只画内容与纱，模糊与材质色由系统出。窗口透明配方不变：两处 clear（window + `FlutterViewController.backgroundColor`）+ `FlutterView.layer` 显式 clear 保险。** LiquidGlass 不可用于此窗**：rim/hairline 族参数再怎么清零，backdrop 缺失的问题都在。

- 结构：状态行（8px 状态点 + 标题 + 录制中的等宽大号计时 + **最右置顶图标**）→ 26px 实时电平波形 → 最近两行转写（`LiveUtterance.text`，时间升序取末尾两条；单行省略、partial 行尾不加光标——完整时间线在主窗「今天」页；空时占位文案；暂停时改为暂停原因）→ 底部按钮行；点按本体无动作，恢复主窗只走右下「打开主窗口」按钮（2026-11-11 用户定：别「点哪儿都回主窗」），pan 起手整窗拖动。
- **置顶图标**（状态行最右，`Key('hud-pin-toggle')`）：默认置顶 = 现状行为；置顶中 `pin`（蓝 = 主动语义）、未置顶 `pinOff`（`onSurfaceVariant` 灰），均 **斜 45° 摆放（头朝右上、尖朝左下）**，tooltip 分别「取消置顶」/「悬浮置顶」；点击翻转本地状态并经窗口私有通道 `setAlwaysOnTop`（bool）改 `NSWindow.level`（floating ↔ normal），会话内保持、重启回默认。
- 语义色走 §2.3 通道：蓝只出现在录制点呼吸（`recording` ↔ `recordingDeep` 900ms 循环，`TickerProviderStateMixin`——呼吸控制器随录制状态反复建/拆，Single 版一生只发一个 ticker，第二次建即抛 multiple tickers）、录制计时与置顶态 pin；青瓷只出现在监听点；**无库默认绿/橙**。
- 底部按钮行：左侧「结束本段」（仅录制中，`square` 图标，收尾当前片段不打断监听）+ 右侧「打开主窗口」。**不放「停止监听」**（2026-10-21 移除：300px 窄窗按钮并排时一次误触 = 之后所有天静默无录音，代价过高——托盘菜单与主窗大开关均有入口）。
- 窗口机制一律不动（AGENTS.md 红线）：一次创建 + show/hide 复用（上游 #484 句柄泄漏）、startDrag → performDrag 拖动手势链、`FlutterViewController.backgroundColor` 三处清黑、`isMovableByWindowBackground` 不开；置顶开关同走窗口私有通道（`setAlwaysOnTop` 只改 `NSWindow.level`，透明/边框/collectionBehavior/尺寸/位置一行不动）；主题变体通道保留推固定值（拍板 3 后变体已退役，HUD 端固定暗色 Prism）。

#### 归置页（`sort_page.dart`）

衬线页面标题 + 副标题 → **`SegmentedControl` Tab 行**（标签带计数：待确认 / 最近删除）→ 两列表（最新在前）：

- **待确认**：`DecorationListItem` + `generateSection` 系（标题 / 时间区间 / `TriageBadge`）；按压展开文字稿与判定按钮（「是正事，参与总结」= `_jadeButtonStyle` 青瓷显式色、「不是正事」与「彻底删除」= `_dangerButtonStyle` dangerInk 显式色、「回放」）；展开区有行内就地播放条（2026-10-23 用户走查「不要打开新页面，就在这里播放」）。
- **最近删除**：危险色（dangerInk 明暗配对）到期倒计时自绘进度条（§2.3 显式色，不用 `LinearProgressIndicator` 的 primary 填充——危险语义） + 「恢复」+「彻底删除」（`style` 传 dangerInk，二次确认走 `showFloatingDialog` + `AlertDialog`，主操作在最后、确认侧 `FilledButton`）。

#### 总结页（`summary_page.dart`）

衬线页面标题 → **`SegmentedControl` 日/周切换**（默认日视图）→ 日视图（`DateSwitcher` 前后箭头 + 居中日期 → 未配模型时 `_LlmKeyHint` 引导卡（primary 7% 淡底 + 35% 描边 + 「去配置」`OutlinedButton` 直达设置大模型分组）→ 空态 / 待生成（左片段清单 + 右 `_PrivacyPanel` 隐私面板）/ 生成中（三步定时动画）/ 完成）。**宽屏 sum-grid 两栏**（右栏 292 固定宽），窄屏上下。

- 完成态：`_markdownHost` = `GptMarkdownTheme` 显式配色的衬线 Markdown（§4.9）+ 操作行（「重新生成」`OutlinedButton.icon`，覆盖前确认弹窗；「发布到飞书」）+「已存至本机」小字 + 右栏隐私面板；失败文案经 `sanitizeSummaryError` 净化后 `scheme.error` 小字。
- 周视图：标题「本周回响 · M月D日—M月D日」+ 说明 → 七天打点行（`_WeeklyDayDot`：有日总结 = primary 实心 8px 圆点，无 = 透明底 + `outlineVariant` 描边空心点；星期简称中文「一二…日」/ 英文单字母）→ 已有周总结的衬线 Markdown（同 `_markdownHost`，Key `weekly-summary-markdown`）/ 空态小字 → `FilledButton.icon`「生成本周回响」（已生成 =「重新生成本周回响」；生成中禁用并换 14px `ActivityIndicator`；失败在打点行与正文之间 `scheme.error` 小字）。
- 飞书链接展示弹窗：`showFloatingDialog` + `AlertDialog` 内 `prism.SelectableText`（可选中复制，复制成功顶部 Banner info）。
- 「去归置 / 回今天」切 Tab 写 `currentTabIndexProvider`（P2-2，与 push 独立实例的旧做法语义一致且按钮可见）。

#### 搜索页（`search_page.dart`）

`prism.SearchField`（300ms 防抖）→ 「包含最近删除」行（`ListRow` 插槽 + `prism.Switch`，默认关）→ 空态（`NullStatus` + `Illustration.search`）或建议词 `Chip` 行（「试一试」，点击填入立即检索）→ 结果（按天分组：`_DayHeader` 天组头 + 片段命中卡 `prism.Card(inert: true)` + `ListRow` 命中句行；命中词**加粗 + primary**；等宽时间戳；天倒序最新在前；先展示前 2 句、点击展开全部；逐句可点进片段详情定位——`SegmentDetailPage(recordingId, initialSeek)` 构造参数直传，`?t=` 已随 URL 路由退役）→ 分页脚（「加载更多」`OutlinedButton`，加载中换 `ActivityIndicator` 并禁用，翻页失败保留按钮可重试；拉完换「没有更多结果了」小字）。

#### 设置页与设置弹窗（`settings_page.dart` / `settings_dialog.dart` / `settings_sections.dart`）

**两条入口共用同一批分组构建函数**（`buildSettingsSection`，分组清单 `SettingsGroupId`：录音 / 总结 / 术语表 / 大模型 / 远程转写 / 飞书 / 存储 / 本机语音模型 / 外观 / 语言 / 隐私）：

- **全屏形态**（Android / 窄屏）：`SafeArea` + `PageFrame`，两组分栏（左右各 `Expanded`、中缝 32px）+ 分栏后**通栏**隐私分组（隐私流向图要整行宽度，塞进半列只能纵排或被裁切）。「已保存」轻提示 = 顶部 Banner info。
- **桌面弹窗形态**（macOS ≥840）：`showFloatingDialog` + 自绘表面卡（scheme surface + `outlineVariant` 1px 描边 + radius 16，无投影——容器层级靠描边表达；设计尺寸 960×640，小屏按可用空间收缩，`insetPadding` 水平 48 / 垂直 40）。内部 = 左列分组导航（176px，`surfaceContainerLow` 底 + 右描边；行式条目 = `PressSurface` tint 按压 + 图标 + 文字，选中浅底胶囊 + `Semantics selected`；11 个分组，textScaler 2.0 下 `Expanded` + 滚动防溢出）+ 右栏选中分组内容；底部 `TextButton.icon` 关闭。支持 `initialSection` 直达某分组（总结页「去配置」直达大模型接口）；弹窗内打开「本机语音模型」先 pop 弹窗再 push（顺序保持：先关弹窗再 push）。
- **外观分组**（2026-11-23 拍板 4 项落地，旧「主色调变体」行已删）：
  - **玻璃档位**（Key `glass-mode`）：`SegmentedControl<String>` 三档 关 / 标准 / 超清（`GlassMode.off/standard/ultra`），**双端默认 standard**（拍板 2）；写 `glassModeProvider` → `config/ui_prefs.json` 落盘 → `PrismApp(liquidGlass:)` watch 重建即时生效（off → null = 关）。
  - **文字大小**（Key `text-size`）：`PopupAnchor` + `PopupMenu` 自组下拉，五档——跟随系统（null）/ 0.85 / 1.0 / 1.25 / 1.5（min/max 钳制 0.85/1.6 与 `PrismApp.textScale` 同口径）；写 `uiTextScaleProvider` 落盘同一文件。这是本轮唯一新增设置项。
  - 持久化：`config/ui_prefs.json`（`UiPrefsService`，原子写 `.tmp` + rename；缺失/损坏回落默认，绝不阻断启动——容错哲学与 `LlmConfigRepository` 对齐）。
- 分组行语言：`SettingsSection`（组外标题 + 描边块）+ `SettingsRow`（`ListRow` 插槽左标题右控件）；开关 ×11 = `prism.Switch`；飞书接收目标 = `PopupAnchor` + `PopupMenu` 自组（4 选项 open_id/user_id/chat_id/email）；密钥输入 = `SecretTextFormField`；供应商协议 = `SegmentedControl`；LLM 供应商域管理（`llm_providers_section.dart`）：指派区（总结/判定两行选择器，跨供应商聚合）+ 供应商列表 + 详情二级视图（内部状态切换，不走路由）+ 删除确认弹窗（dangerInk style）；「数据存储路径」行（`storage_path_row.dart`，仅 macOS）：`showFloatingDialog` 确认 / 进度（`dismissible: false` + `LinearProgressIndicator`）/ 失败（Banner error）。

#### 子页（`models_page.dart` / `model_setup_panel.dart` / `segment_detail_page.dart`）

- **本机语音模型页**：`PrismScaffold` + `ScaffoldBar` + `AppBar`（返回键 = Prism Glyph chevronBack），限宽 720 居中，跟随系统亮暗。内容 = `ModelSetupPanel`（引导第 3 步共用）：
  - 环境 chips 行：`TonalChip`（ok = 青瓷对勾、warning = primary、blocked = dangerInk、检查中 = 12px `ActivityIndicator`）+ 行尾「重新检查」`TextButton`；
  - 档位卡：`PressSurface` 自绘（选中 = 青瓷 45% alpha 描边 + 8% 淡底，未选中 = `surfaceContainerHigh` 底 + `outlineVariant` 描边，radius 13；已装 = 青瓷 tag、推荐 = 蓝 tag、等宽体积；max 档卡另有「桌面推荐」说明行，不用推荐 tag 的蓝语义）；下载中锁定切换；
  - 「下载内容」清单：`ListRow` 插槽（左文件名、右状态字 + 等宽计数），状态即颜色——待下载 = `onSurfaceVariant` 弱化、下载/校验中 = primary（主动）、已完成 = 青瓷 + check；全部完成时整节隐藏；
  - 下载进度块：`LinearProgressIndicator(value:)`（primary 填充）+ 等宽「已收 / 总量 · 百分比」（0.5s 节流上屏，进度条与字节计数实时）；
  - 操作行：`FilledButton.icon`（暂停/继续/重试/开始或切换档位下载）+ footer；失败错误用 `scheme.error` 小字；
  - 实时字幕模型小节：目录逐型号 `ListRow`（左型号名 + 说明、右状态与动作：使用中 = 青瓷「使用中」+ 删除、已装未用 = `OutlinedButton`「设为使用」、未装 = `OutlinedButton.icon`「下载 · 体积」、下载中 = 暂停按钮 + 220px 青瓷 4px 细进度条——「下载=主动」在此用青瓷细条，走查确认观感后回填口径）。
- **片段详情页**：`PrismScaffold` + `ScaffoldBar` + `AppBar`；头部元信息行（等宽 `09:00 – 09:03` 时间段 + 总时长）→ 播放条（`IconButton.filled` 播放/暂停 + `prism.Slider(divisions:)` 按秒吸附定位）+ 操作排（`TonalButtonGroup`：音源切换 降噪版/原始版 + 倍速 1.0/1.5/2.0）→ `SpeakerTimeline` seek（带定位跳入 `initialSeek > 0` 自动播放）→ 文字稿行（`ListRow` + `PressSurface`，当前播放句 primaryContainer 50% alpha 淡底；说话人标签 `speakerPalette` 循环）。

#### 首启引导（`onboarding_page.dart`）

三步（隐私说明 → 麦克风与通知授权 → 下载本地语音模型），整页 Prism（环 13 清零后无 Material 壳）。页头 `_StepHeader`：20px 圆圈（圈内等宽数字 + tabular figures）+ 步骤名 + 步骤间 40px 发丝线；已完成 = 青瓷对勾 + 青瓷 12% 淡底、当前 = primary 描边（非文字内容 3:1 达标）且数字走亮色 recordingInk / 暗色 recording（§2.4#6）、未来 = 灰（`outlineVariant` 描边 + `onSurfaceVariant`）；整行 `FittedBox.scaleDown` + minWidth（textScaler 2.0 不溢出）。操作行：`_ObFoot` = 正文底部左 quiet 按钮（「上一步」）+ spacer + 右主按钮（「开始使用」，Key `onboarding-finish`）；步与步 250ms AnimatedSwitcher 过渡。第 0 步含隐私流向图（§4.11）。

### 4.11 隐私流向图（`ui/widgets/privacy_flow.dart`）

隐私流向图（麦克风 → 降噪后音频 → 本机「音频不出第三方」→ 仅文字 → 你配置的大模型）在首启引导第 0 步与设置页「隐私 · 一直在你眼前」两处出现，是全应用唯一的隐私承诺图示。**任何窗口尺寸与字号下都必须完整可见**——被裁掉一半等于没承诺。

- **版式由自身可用宽度决定，不读窗口宽度**：`LayoutBuilder` 实测后二选一。宽度够（≥688pt × 文字缩放）**且**三段说明实测行数都不超过 6 行时横排；否则改纵向堆叠。
- **横排**：三条节点按 3:4:3 分宽（本机节点说明最长），之间是 104pt 的箭头列（`arrowRight` + 居中标签），外层 `IntrinsicHeight` 让三张描边块等高。
- **纵向**：三张节点按整行宽铺满，箭头为 `arrowDown` + 标签的 `Wrap`（窄处自动折行）。
- **禁止**用固定节点宽 + 横向滚动（2026-10-20 之前的做法）：macOS 滚动条默认不可见，用户根本发现不了还有内容。设置页因此把隐私分组从双列之一改成**分栏之后的通栏**（§3.2）。

---

## 5. 明暗与玻璃

### 5.1 明暗

- **跟系统**：`PrismApp` 同时注册 `theme` / `darkTheme`（`EchoPrismTheme.light/dark`），`themeMode` 由 `TodayEchoApp` 构造参数传入、默认 `ThemeMode.system`（`apps/today_echo/lib/ui/app.dart`）；亮暗切换走 Prism ThemeCrossFade 淡入淡出。App 内不提供手动亮暗开关。
- **亮色（暖纸 `#F1EEE8`）**：白天线下开会、MacBook 常亮桌面的主场景。
- **暗色（夜墨 `#0D1015`）**：晚上回看「今天干了什么」的场景——产品定位就是「夜里回响成文字」，系统切暗色时 App 自然进入夜色。暗色下 `toPureBlack` 不启用（夜墨底保留）。
- **例外**：HUD 子窗永远暗色（§4.10）；加载/错误过渡态也走 Prism 主题（亮暗随系统）。

### 5.2 玻璃三档与使用边界

- **设置三档**：关（`liquidGlass` 不传 = null）/ 标准 `standard` / 超清 `ultra`；**双端默认 standard**（2026-11-23 拍板 2），ultra 永不做默认。
- **用玻璃（浮起来的东西）**：

| 表面 | 说明 |
|---|---|
| Android 浮动 `NavigationDock` | 唯一常驻玻璃；dock 阴影随配色亮度 |
| **HUD 子窗** | **原生真玻璃**（2026-11-25 拍板）：`NSVisualEffectView`（hudWindow 材质）垫在 Flutter view 底下，系统合成器采样桌面实时模糊；Dart 只叠夜墨纱 0.70 + 描边（§4.10） |
| `AlertDialog` / `showFloatingDialog` | 库内 alert 样式自带玻璃 |
| `PopupMenu`（PopupMenuCard） | 菜单卡玻璃（含自组下拉的菜单层） |
| Banner | 顶部轻提示玻璃 |
| 浮动 sheet / showFormSheet 移动态 | 浮层玻璃 |

- **不用玻璃（固定表面，慎用区）**：

| 表面 | 原因 |
|---|---|
| 桌面 NavigationSidebar | 固定表面；玻璃对静态侧栏只有成本没有收益 |
| 页面背景、Card、行式列表 | 内容层玻璃会毁掉可读性；玻璃只给浮层 |
| 日历面板、录音状态卡、波形 | 自绘件贴 token 即可，不裹玻璃 |
| 固定底栏 NavigationBar（回退形态） | docked 形态玻璃折射本就有限 |

- **降级链（M1）**：设备不支持 shader 滤镜（`isShaderFilterSupported=false`）或 shader 加载失败 → 库内自动「只磨砂不折射」，无报错无感知；shader 加载失败进程内永久跳过属库行为，接受。
- **动画收尾闪烁（M7）**：每个弹窗/菜单/Banner 走查时专门盯动画最后一帧（FlClash #3077/#3080 同类）——出现时处置顺序：① 记录（哪个弹层、明暗、档位）；② 该弹层局部关玻璃兜底（`prism.LiquidGlassScope(enabled: false, ...)` 包裹该弹层子树）；③ 不许带闪烁合并。Android 真机专项：玻璃开启（standard）下稳定性走查（Adreno Vulkan 前科，M2 必验项），异常时引导用户到设置改回关玻璃。

---

## 6. 大字号 / 明暗 / 无障碍验收要点

- **textScaler 2.0**：每个页面/弹窗必跑（旧口径沿用）。重点盯：行式列表 trailing 不被挤换行、`SegmentedControl` 标签省略而非溢出、弹窗按钮横排转纵排、自组下拉锚点行不撑破、侧栏/dock 计数角标不撑破导航项。溢出先自查布局，库内缺陷记 issue 并本地绕过（限高/换组件），**不许带溢出合并**（M8）。
- **应用级文字大小 × 系统缩放叠加**：设置「文字大小」改 `PrismApp.textScale`（null = 跟随系统，min/max 钳制 0.85/1.6）；最坏组合（应用最大档 1.5 × textScaler 2.0）必须跑一遍；改动即时生效、持久化重启保持（拍板 4）。测试口径：PrismApp 的 `_TextScale` 在 textScale==null 时读 `platformDispatcher.textScaleFactor`（**不读继承的 MediaQuery**），用例必须设 `tester.platformDispatcher.textScaleFactorTestValue = 2.0`（外层包 MediaQuery textScaler 是假绿）。
- **明暗**：每块明暗各跑一遍（M12）；明暗切换观察 Prism ThemeCrossFade 淡入淡出正常；页面取色若出现旧色值残留按缺陷处理。
- **对比度**：正文 AA（4.5:1）；蓝 0xFF3B82F6 在亮色暖纸底上只有 3.2:1——**亮色下的蓝文本/图标一律用 Ink 档（`recordingInk` 0xFF1D4ED8）**，实心底上才用蓝本色；暗色下 TextButton 主要落点是弹窗（block 表面 0x2F323C）与卡片（card 表面 0x22262F），蓝文本一律用 `recordingInkDark`（0xFF60A5FA，对 card 5.96:1、block 5.03:1 ≥4.5:1）——「recording 本色对夜墨底 5.2:1 / 对图标墨黑底 4.7:1」只适用 scaffold 夜墨与菜单栏图标两个固定表面，不构成按钮落点达标依据（换蓝复检 P2）；青瓷文本亮色下用 `jadeDeep`（0xFF477462）；危险亮色用 `dangerInk`（0xFF945151）。
- **语义与键盘**：Switch/ActivityIndicator/Slider 必须给 `semanticLabel` 或确认库内默认语义；焦点环（FocusRing）可见；「减少动态效果」开启时玻璃与动效的表现列入走查（ActivityIndicator/骨架停止动画、HUD 呼吸点不启动属预期）。
- **可点击区域** ≥44×44；桌面密度 compact 下也要保住触控下限（行内播放键 40×40 为既有产品决策，BACKLOG 环 6 记录在案）。

---

## 7. 反例清单（明确不要做）

1. **不要绿色（青瓷一族除外）**——用户明确不喜欢绿色；2026-10-14 裁决：唯一豁免是青瓷一族（`jade #8FBBA9` / 亮色 `jadeDeep #477462`），只用于监听·确认·成功语义，其他任何状态/图表/徽标仍不引入绿色。
2. **不要多色渐变**——进度条、按钮、文字都不用渐变；进度强调从头到尾单一蓝（下载进度条填充 = primary）。
3. **不要 Material 组件与 Material 风格**——仓库已 Material 清零（`material.dart` import 归零、Material 本地化委托已删）；不引回 Material 组件（它们需要 Material ThemeData 祖先，且默认色是库绿/库橙/iOS 红）。组件一律 `prism.` 前缀。
4. **界面不许出现库默认绿/橙/iOS 红**——successContainer/warningContainer（绿 0xFF4CAF50 系 / 橙 0xFFFF9800 系）、BannerLevel.success/warning、`AlertDialog(destructive: true)` 全部禁用（§2.3）。
5. **不要 FAB**——导航只有宽屏侧栏与窄屏浮动 dock，页面内不放悬浮按钮；主要动作用 FilledButton 放在固定位置。
6. **状态色不得当装饰**——蓝 = 录制与主动操作（含交互选中态，primary 族）；青瓷 = 监听与确认；青灰 = 处理中；dangerInk = 最近删除与危险。其余界面保持近乎无彩。
7. **不要硬编码散落的 hex**——品牌色/状态色只允许在 `EchoColors`（`theme.dart`，含 `speakerPalette` 说话人五色）一处定义；页面代码一律取 `ColorScheme` 语义角色或 `EchoColors` 常量；裸 `Color(0x…)` 只允许在 §2.4 第 5 条例外里（自绘件深/亮档、透明底、文件级命名常量）。
8. **不要让数字跳动**——所有随时间变化的数字必须加 `FontFeature.tabularFigures()`（见 §3.4）。
9. **不要用暗色 token 直接上亮色**——主色/暗色族状态色（蓝/青瓷/青灰/红）对暖纸底对比度不足（蓝 3.2:1，青瓷/青灰/红 1.8–2.7:1），亮色一律用对应 Ink 档（`recordingInk`/`jadeDeep`/`slateInk`/`dangerInk`，均 ≥4.5:1）。
10. **玻璃不要给固定表面**——玻璃只给浮层（浮动 dock、弹窗、菜单、Banner、浮动 sheet、HUD 子窗）；页面背景/卡片/行式列表/自绘件/桌面侧栏不玻璃（§5.2）。

---

## 8. 交互基准与裁决记录

### 8.1 原型交互基准（`docs/今日回响 产品设计原型/`）

2026-10-14 新增的可交互 HTML 原型（React + Babel，无构建依赖，浏览器直接打开 `index.html`），实现新功能界面时以它为**交互行为**基准：双端外壳（macOS 菜单栏 + 常驻侧栏、Android 底部导航）、五页面（今天 / 归置 / 搜索 / 总结 / 设置）、四个演练场景（常规 / 降噪未就绪 / 磁盘空间不足 / 无可总结片段）、首启引导三步。**该原型的视觉语言（「灯下誊写」与「月浸靛青」两套主题与 token）已被 Prism 液态玻璃取代，只取行为不取色**；组件行为以 prism_ui 技能条目（`.agents/skills/prism-ui/references/`）为准。

### 8.2 裁决记录

**2026-10-14（用户）**

- **青瓷保留**（「按照原型来做」）：jade `#8FBBA9` = 监听/确认/成功；亮色文本档 jadeDeep `#477462`（对 paper 4.6:1）。
- **蓝 = 录制 + 主动**（2026-11-24 起主色换蓝，琥珀退役）：取代旧「红橙只属录音中」条款；亮色文本档 recordingInk `#1D4ED8`、slateInk `#626C7D`、dangerInk `#945151`（全部对 paper ≥4.5:1，WCAG 实测）。
- **两套品牌字体引入**：NotoSerifSC + JetBrainsMono（pubspec fonts 注册，`EchoFonts` 为唯一定义处）。
- **说话人五色**：属品牌色定义，集中在 `EchoColors.speakerPalette`。

**2026-10-16（用户）**

- **「回响 · 极光」皮肤移除**：首启引导页与「设置 → 本机语音模型」页按原型标准主题回归；下载进度改用聚合进度条，品牌色唯一定义处回到 `theme.dart` 的 `EchoColors`。
- **HUD 整窗可拖**：pan 手势 + FFI `performWindowDragWithEvent:` 派发 AppKit 主线程的实现与手势竞技场语义见 §4.10 HUD。

**2026-11-09（用户）**

- **HUD 小窗换 desktop_multi_window 重做**：窗口无边框 + 背景透明 + 置顶（floating）+ 全屏可见；实现走原生回调配样式（§4.10 HUD 与 CONTRIBUTING「多窗口备注」）。透明根因（`FlutterViewController.backgroundColor` 默认黑）与拖动手法（手势 → startDrag 通道 → `performDrag`，弃 `isMovableByWindowBackground` 的原因）见 §4.10。
- **HUD 点按不恢复主窗**（2026-11-11 起）：恢复只走右下「打开主窗口」按钮，本体不挂 tap。

**2026-11-23（用户，Prism 迁移轮拍板 4 项）**

1. **Android 底栏 = 浮动 NavigationDock 玻璃 dock**（用户主动选玻璃质感，接受误触风险）；固定 `NavigationBar` 仅作异常回退，dock 误触列入 Android 专项观察项（M2 必验）。
2. **玻璃双端默认 standard**：macOS 与 Android 均默认标准档；设置三档 关 / 标准 / 超清，ultra 永不做默认；Android 真机走查必须专项验玻璃开启下的稳定性，异常时建议用户改回关。
3. **旧「灯下誊写 / 月浸靛青」主题全删**：AppThemeVariant 变体机制一并移除，只留 Prism 新主题一套；蓝 seed 色值迁入 Prism 主题（2026-11-24 主色由琥珀换标准蓝，见下条记录）。
4. **设置新增「文字大小」行接 `PrismApp.textScale`**：本轮唯一新增设置项；验收须覆盖设置改动即时生效、与系统 textScaler 叠加不溢出（textScaler 2.0 × 应用最大档最坏组合）、持久化重启后保持。

**2026-11-23（语义色通道定夺）**

- `ColorSchemeExtension.success/warning/destructive` 是只读 getter 且值库内固定（success=绿 0xFF4CAF50 系、warning=橙 0xFFFF9800 系、destructive=iOS 红），无法覆盖 → 青瓷/青灰/dangerInk 全部以**页面显式色**表达（§2.3 通道表）。
- `BannerHost` 成功/处理中一律 `BannerLevel.info`（中性）；危险按钮不用 `AlertDialog(destructive: true)` 用 `style` 传 dangerInk；走查验收新增「界面不许出现库默认绿/橙」。

**2026-11-24（用户，主题主色换蓝）**

- **主色 = 标准蓝 `#3B82F6`，琥珀全退役**：seed/recording 换 `#3B82F6`（tinted fromSeed 亮色 primary 即种子本色，暗色抬亮为 `#458AFE`）；recordingDeep `#2F6BD8`（按下/呼吸档）、recordingInk `#1D4ED8`（亮底文本，对 paper 5.8:1 ≥4.5:1）、recordingOn `#FFFFFF`（蓝底文字，对 `#3B82F6` 3.7:1 AA-large 达标；正文级蓝底建议用 recordingDeep 实心底，白字 5.0:1）。录制点/波形/计时等「录制与主动」语义全部换蓝，不再保留琥珀。
- **界面最终色板**：蓝（主色）+ 青瓷（监听/确认）+ 青灰（处理中）+ dangerInk（危险）；青瓷/青灰/dangerInk 色值不变。
