# UI.md — Prism 液态玻璃界面规范（prism-ui-migration 轮）

> 本文是迁移轮的界面规范：替代 `docs/DESIGN.md` 的「灯下誊写」基调（旧主题已拍板全删）。
> 组件一律用 prism_ui（git 引入，ref `6c47901`），组件行为以 `.agents/skills/prism-ui/references/` 对应条目为准；
> 本文只定「用什么、什么参数、什么边界」。产品语义以本轮 PRODUCT.md 与 `docs/PRODUCT.md` 为准。
> 组件用法参照 FlClash 实装（`lib/application.dart`、`lib/manager/theme_manager.dart`、`lib/views/theme.dart`）。

## 1. 选定方向：Prism 液态玻璃

- **关键词**：液态玻璃、蓝信号、安静表面。玻璃质感由 Prism 体系提供；色彩仍然「是状态不是装饰」——蓝只出现在录制与主动操作上，青瓷只出现在监听与确认上，其余界面保持中性。
- **大胆只花在一处**：液态玻璃。折射与霜化只给「浮起来的东西」（浮动 dock、弹窗、菜单、Banner、浮动 sheet），页面固定表面一律不玻璃——玻璃越少，玻璃越值钱。
- **为什么适合这个产品**：全天录音工具的界面大部分时间是「背景存在」，玻璃的透明感让内容层始终可读；而蓝录制点、青瓷监听态这些高频状态信号在玻璃上反而更醒目。用户已拍板此基调（2026-11-23），不再做方向选择。

## 2. 主题接线

### 2.1 根节点

- `PrismApp` 替换 `MaterialApp.router`（go_router 一次性退役）。关键参数（对齐 FlClash `lib/application.dart`）：
  - `theme` / `darkTheme`：本文 §2.3 建的两套 `prism.ThemeData`；`themeMode` 跟随系统（Prism 自带 ThemeCrossFade 淡入淡出）。
  - `localizationsDelegates`：AppLocalizations + 新写 `AppUiLocalizations implements UiLocalizations`（20 条映射自有 ARB，中英两份）+ GlobalWidgetsLocalizations；**过渡期保留 GlobalMaterialLocalizations**，清零步删除。
  - `textScale` + `minTextScale` / `maxTextScale`：接设置页新增「文字大小」行（本轮唯一新增设置项）。
  - `liquidGlass`：设置三档（关 / standard / ultra），**双端默认 standard**（2026-11-23 拍板）；`null` 即关。**HUD 子窗固定 standard**（独立 engine 读不到主窗 glassModeProvider，不跟设置档位；见 §5.1）。
  - `stackedBanners` / `bannerTopInset`：按 FlClash 移动视图口径接。
  - `builder`：内挂 `ViewScope(size, isMobile, windowControls)`，断点沿用 **840**（`isMobile = width < 840`），macOS 喂 `windowControls` 红绿灯占位。

### 2.2 ColorScheme：蓝 seed + 语义映射

```dart
// 亮色（暗色把 brightness 换成 Brightness.dark）
var scheme = prism.ColorScheme.fromSeed(
  seedColor: const Color(0xFF3B82F6),   // 蓝（EchoColors.seed，2026-11-24 拍板换蓝）
  brightness: Brightness.light,
  style: prism.ColorStyle.tinted,       // 见下方选型说明
);
// scaffoldBackgroundColor 是 ThemeData 参数（见 §2.3）：
// 亮 = 暖纸 0xFFF1EEE8，暗 = 夜墨 0xFF0D1015
// 注意：ColorScheme 无 success/warning/destructive 可写字段（6c47901 源码
// 核实，v0.1.3/main 亦同）——语义色不进主题层，走页面显式色，见 §2.2a。
```

- **ColorStyle 选 `tinted`**：`vivid` 对蓝太艳（违背「色彩是状态不是装饰」），`monochrome` 丢掉蓝辨识度，`soft`（tonal spot）会把蓝洗淡；`tinted` 保留较鲜明主色同时压住饱和度，与蓝「小面积信号色」的用法最匹配。若走查发现 tinted 的容器色仍偏艳，回退 `soft` 再验（一次只改这一个参数）。
- **error 不另设**：fromSeed 自带 error 角色（红），错误语义保持库色；旧 `EchoColors.error`（0xFFB3261E）退役。
- **语义色（青瓷/青灰/危险）不走 ColorSchemeExtension**：`ColorSchemeExtension.success/warning/destructive` 是只读 getter 且值库内固定（success=绿 0xFF4CAF50 系、warning=橙 0xFFFF9800 系、destructive=iOS 红），**无法覆盖**。青瓷=监听/确认、青灰=处理中、dangerInk=危险 的语义全部以**页面显式色**表达（见 §2.2a）。

### 2.2a 语义色通道（页面显式，2026-11-23 定夺）

| 语义 | 色值（亮/暗） | 表达通道 | 禁止 |
|---|---|---|---|
| 蓝：录制与主动（主色） | 0xFF3B82F6 / 暗色走 fromSeed 派生（0xFF458AFE） | primary 族（fromSeed）+ 自绘处显式 | 映射 warning（库橙） |
| 蓝：暗色表面文本档（换蓝复检 P2 新增） | recordingInkDark 0xFF60A5FA | ButtonTheme.text 暗色槽 + 录音态「立即处理」显式档；recording 本色对暗色 card 0x22262F 仅 4.12:1、block 0x2F323C 仅 3.48:1 均不达正文 AA，暗色蓝文本一律走本档（对 card 5.96:1 / block 5.03:1 实测） | 暗色 TextButton 用 recording 本色 |
| 青瓷：监听/确认/成功 | 0xFF8FBBA9 / 0xFF477462 | **TonalChip/状态卡/自绘件显式传色**；成功提示走 Banner info 级（中性） | 映射 success（库绿）；BannerLevel.success（绿） |
| 青灰：处理中 | 0xFF97A1B2 / 0xFF626C7D | TonalChip/内联状态显式传色 | 映射 warning（库橙）；BannerLevel.warning |
| 危险：最近删除/彻底删除/失败 | 0xFF945151 / 0xFFB58585 | 按钮 `style` 传 dangerInk 前景色；徽章显式传色 | `AlertDialog(destructive: true)`（库 iOS 红） |

组件级落实（源码 6c47901 核对）：
- `TonalChip`：`color`/`foregroundColor` 为必填参数——语义徽章直接传青瓷/青灰/危险色值。
- `TextButton`/`FilledButton`：支持 `style`（ButtonStyle）覆盖前景色——危险动作用 style 传 dangerInk，不用库红。
- `BannerHost.show()`：只接受 `BannerLevel`，颜色库内固定。**成功/处理中轻提示用 `BannerLevel.info`（中性无填充）**，语义靠文案/图标；`error` 级保留（错误红符合既有语义）。
- 走查验收新增一条：**界面不许出现库默认绿/橙**（successContainer/warningContainer 的绿 0xFF4CAF50 系、橙 0xFFFF9800 系），发现即按语义色通道修正。

### 2.3 ThemeData 组装

```dart
prism.ThemeData(
  colorScheme: scheme,                       // §2.2
  scaffoldBackgroundColor: ...,              // 亮=暖纸 0xFFF1EEE8 / 暗=夜墨 0xFF0D1015
  fontFamily: <系统主字体，不指定则用 Prism 默认>,
  fontFamilyFallback: ...,                   // 中日韩回退链可用 prism.appFontFamilyFallback
)
```

- **字体角色（旧 EchoFonts 迁入，语义不变）**：
  - 界面主字体：跟随系统（Prism 默认），不再全站衬线。
  - `Noto Serif SC`（衬线）：只保留两处——页面大标题、总结正文。页面级显式 `TextStyle(fontFamily: 'NotoSerifSC', fontFamilyFallback: ['Songti SC', 'serif'])`，不进 Prism ThemeData（Prism 文字层级 AppTextStyle 是无衬线体系，混入会破坏其层级一致性）。
  - `JetBrains Mono`（等宽）：计时、时间戳、数字读数（连续天数、存储用量）。同样页面级显式样式。
- **文字层级**：一律用 `prism.AppTextStyle`（display/largeTitle/title1/pageTitle/title2/title3/headline/body/callout/subheadline/footnote/caption1/caption2），不再自造字号。页面标题对应 `pageTitle`，行标题 `body`（强调字重），元数据 `caption1`。
- **圆角**：用 Prism 体系（`AppCorner` 常量 none/xs/sm/md/lg/xl/xxl/alert/full；卡片默认中等圆角，弹窗 `alert`）。旧 14px 卡片圆角不再手写。
- **密度与触控**：桌面默认 `compact` + `shrinkWrap`（Prism ThemeData 默认），Android 保持默认 `standard` + `padded`。可点击区域 ≥44×44（`kMinInteractiveDimension`）。
- **AppThemeVariant / EchoPalette / EchoTheme 整体删除**：页面取色只走 `prism.ColorScheme.of(context)` 与语义扩展（success/warning/destructive），不再有 ThemeExtension token 通道。

## 3. 色彩 token 迁移表（旧 EchoColors → Prism）

### 3.1 迁入（保留语义）

| 旧 token | 色值 | 去向 |
|---|---|---|
| `recording` / `seed` | 0xFF3B82F6 | **ColorScheme.fromSeed 的 seedColor**（2026-11-24 换蓝，旧琥珀 0xFFE2A75C 退役）；录制点、波形、计时由 Prism primary 族承接；主按钮底色走 recordingDeep（白字 5.0:1，见下两行） |
| `recordingDeep` | 0xFF2F6BD8 | 按下态/呼吸点：页面自绘处（波形柱、录制点）显式保留，不进 scheme |
| `recordingInk` | 0xFF1D4ED8 | 亮色底上的蓝文本/小图标（自绘处显式用；对暖纸底 5.8:1 ≥4.5:1 AA；primary 即种子本色、不做对比度适配（tinted 的 tone clamp 35–60 对种子原样返回），亮色蓝文本一律由消费点显式按 Ink 档保证） |
| `recordingInkDark` | 0xFF60A5FA | 暗色底上的蓝文本（换蓝复检 P2 新增：ButtonTheme.text 暗色槽 + 录音态「立即处理」显式档；对暗色 card 表面 0x22262F 5.96:1、block 表面 0x2F323C 5.03:1 双达标；recording 本色对这两表面仅 4.12:1 / 3.48:1；「对夜墨底 5.2:1 / 图标墨黑底 4.7:1」只适用 scaffold 夜墨与菜单栏图标两个固定表面，不是按钮落点基准） |
| `recordingOn` | 0xFFFFFFFF | 蓝实心底上的文字（对 0xFF3B82F6 3.7:1，仅 AA-large；正文级蓝底一律用 recordingDeep 实心底，白字 5.0:1；主按钮 FilledButton 经 ButtonTheme.filled 落 recordingDeep 底 + 本档白字——标签 15px w600 属正文级，onPrimary 默认白字不达 AA） |
| `jade` | 0xFF8FBBA9 | **页面显式语义色**（监听中、已确认正事；TonalChip/状态卡显式传色）——不走 ColorSchemeExtension.success（库绿） |
| `jadeDeep` | 0xFF477462 | 亮色下确认类文本/描边：自绘处显式用 |
| `slate` / `slateInk` | 0xFF97A1B2 / 0xFF626C7D | **页面显式语义色**（处理中徽章 TonalChip 显式传色）——不走 ColorSchemeExtension.warning（库橙） |
| `danger` / `dangerInk` | 0xFFB58585 / 0xFF945151 | **页面显式语义色**（最近删除、彻底删除按钮 style 传色、失败徽标）——不走 AlertDialog.destructive（库 iOS 红） |
| `speakerPalette` 五色 | 9FB4C7/A9C4B4/C9B48A/B7A9C7/C7A9A9 | **原样保留**：说话人时间轴自绘专用，低饱和不抢状态色，集中一处定义 |
| `paper` / `night` | 0xFFF1EEE8 / 0xFF0D1015 | **scaffoldBackgroundColor**（亮/暗），保住「暖纸/夜墨」的底色记忆 |

### 3.2 退役（随 Material 一起删）

| 旧 token | 处置 |
|---|---|
| `moon*` 全族（17 色） | 月浸靛青变体已拍板全删，色值不迁 |
| `line` / `lineSoft` / `hairline` | Prism outline / 分隔线角色接管，不再手调描边色 |
| `surfaceDark` / `sidebarDark` / `panel` | Prism SurfaceLevel（page/card/block/inset）与 ElevatedSurface 接管分层 |
| `inkBlock` | 录音状态卡墨黑底：该卡重贴 Prism token（Card + 深色 SurfaceLevel），不再用独立色值；若走查观感需要深底，用 scheme 表面角色 copyWith，不新造 token |
| `paperInk`/`paperMuted`/`nightInk`/`nightMuted`/`nightFaint` | Prism onSurface / onSurfaceVariant（淡化文字用 TextStyleExtension）接管 |
| `error` 0xFFB3261E | fromSeed 自带 error 角色 |

**纪律**：迁移后页面代码不得出现裸 `Color(0x...)`（说话人五色、自绘件深/亮档、以及 §2.2a 的语义色显式通道例外，集中在各自定义处）；一切取色走 `ColorScheme.of(context)` 或 §2.2a 显式色。

## 4. 组件形态规范

导入约定：`import 'package:prism_ui/prism_ui.dart' as prism;` + `import 'package:prism_ui/icons/icons.dart' as icons;`。与 Material 同名的控件（Switch/TextField/Slider/Chip/Checkbox…）一律 `prism.` 前缀，混排期尤其如此。

### 4.1 导航

| 形态 | 组件 | 关键参数与约定 |
|---|---|---|
| 桌面侧栏（≥840px） | `prism.NavigationSidebar` | `destinations`/`selectedIndex`/`onSelected`/`expanded`/`onToggle`；macOS 把红绿灯占位传 `windowControls`；收缩态图标条 + 展开态标签列表；不玻璃（固定表面） |
| Android 底栏 | `prism.NavigationDock`（浮动玻璃 dock） | `NavigationDockDestination`（glyph + 标签）；正文底部避让用 `NavigationDock.insetOf(context)`；**用户已拍板浮动 dock 为默认形态**（固定 `NavigationBar` 仅作异常回退），误触列入 Android 专项观察项，异常时提示回退固定 `NavigationBar` |
| 页面顶栏 | `prism.PrismScaffold` + `ScaffoldBar` 包 `AppBar` | AppBar 无独立表面；动作区用 `AppBarActionButton` |
| 页面到达 | `HomeRoute` / `CardPageRoute` 栈 | Prism 卡片转场；子页进入即卡片推入；不用 go_router |

### 4.2 行式列表（最高频形态）

- **分组区段**：`prism.generateSection(title:, items:, footer:, actions:)`——标题、行组、尾注一体；纯间距区段用 `ListSectionGap`。
- **标准行**：`prism.DecorationListItem(title:, subtitle:, leading:, trailing:, onPressed:, isSelected:)`——自带卡片、圆角、分隔线、按压联动；纯布局行用 `prism.ListRow`（`title` 必传，`ListRowAlignment.top` 用于多行侧内容）。
- **左右分置行**（旧 SplitRow 全部退役）：`ListRow` 的 `title` / `trailing` 插槽天然左右分置（设置行左标题右控件、下载清单左文件名右状态）。**不要再用 Wrap + spaceBetween**——那是旧坑，ListRow 从根上解决。
- **长列表**：`SliverPrismList` / `PrismListView`（估算行高懒加载，E6 数据非常多场景）；增删动画用 `KeyedAnimatedList` / `AnimatedEntries`。
- **今天页时间线行**：DecorationListItem + trailing 放 `MetaChip`（时长）或状态徽章。

### 4.3 卡片与表面

- `prism.Card(onPressed:, isSelected:, isError:, inert:)`：可按压卡片（片段卡、录音状态卡）；纯展示卡 `onPressed` 省略。
- 表面层级用 `SurfaceLevel`（page → card → block → inset），暗色逐级抬亮由体系管理；不要手动叠色。
- 空状态：`prism.NullStatus(illustration:, label:, description:, action:)` + `EmptyIllustration`（今天页无录音、搜索无结果，E5/E8 场景）。

### 4.4 表单与输入

| 形态 | 组件 | 约定 |
|---|---|---|
| 文本输入 | `prism.TextField` / `prism.TextFormField` | `prism.InputDecoration`（Prism 版，勿混 Material 版）；多行 maxLines、计数 maxLength |
| 搜索框 | `prism.SearchField` | 搜索页唯一入口；清除按钮本地化来自 UiLocalizations.clearSearch |
| 密码/密钥 | `prism.SecretTextFormField` | LLM key、飞书 Secret 输入 |
| 开关 | `prism.Switch(value:, onChanged:, semanticLabel:)` | 11 处 Material Switch 全换；**semanticLabel 必填**（读屏） |
| 滑条 | `prism.Slider(value:, min:, max:, divisions:, label:)` | 有档位的一律给 `divisions`（吸附 + 拖动标签） |
| 分段控制 | `prism.SegmentedControl<T>(segments:, value:, onChanged:)` | 高度固定 44；总结页日/周切换、归置页 Tab 行用它替换页内 Tab |
| 复选 | `prism.Checkbox` | 含混合态；「包含最近删除」开关若语义是布尔用 Switch |
| **下拉（自组）** | `prism.PopupAnchor` + `prism.PopupMenu` | 替换唯一一处 DropdownButtonFormField（飞书接收目标 4 选项：open_id/user_id/chat_id/email）；行式锚点显示当前值 + `icons.Glyphs.caretDown`，菜单项 `PopupMenuItem(label:, onPressed:)`，分组用 `PopupMenuSection`，勾选型用 checked 项 |
| 提示气泡 | `prism.Tooltip` / `HoverTooltip` / `TooltipText` | 6 处替换；桌面悬停、移动长按 |

### 4.5 按钮

| 层级 | 组件 | 用途 |
|---|---|---|
| 主操作 | `prism.FilledButton` | 每屏至多一个：生成总结、确认删除的确认侧 |
| 次级填充 | `prism.TonalButton(label:, glyph:, onPressed:)` | 行内/区块级动作：恢复、重新生成 |
| 描边 | `prism.OutlinedButton` | 表单里的中性次级动作 |
| 文字 | `prism.TextButton` / `.icon` | 弹窗取消侧、行尾链接式动作 |
| 图标按钮 | `prism.IconButton` | 工具栏动作；异步动作期转圈用 `AppBarActionButton` |
| 成组 | `prism.TonalButtonGroup` | 相邻小动作组合（如详情页操作排） |
| 危险 | FilledButton/TextButton + `style` 传 dangerInk 前景色 | 危险动作色走页面显式 dangerInk（0xFF945151 亮 / 0xFFB58585 暗），**不用** `AlertDialog(destructive: true)`（库固定 iOS 红，§2.2a） |

### 4.6 弹窗与弹层

| 场景 | 组件 | 约定 |
|---|---|---|
| 确认弹窗（15 处 showDialog） | `prism.showFloatingDialog` + `prism.AlertDialog(title:, child:, actions:)` | 最后一个 action 是主操作；**危险确认不用 `destructive: true`**（库 iOS 红）——按钮 `style` 传 dangerInk 显式色（§2.2a）；弹窗自带 alert 玻璃样式 |
| 宽屏大弹窗（设置双栏 960×640、日历弹窗） | `prism.showFormSheet` / `FormSheetRoute` | 宽屏居中表单卡、移动端底部 sheet，一个 API 两形态 |
| 侧滑面板 | `prism.showModalSideSheet` | 宽屏侧边流程（如引导/详情扩展），配 `showExtend` 按宽度自适应 |
| 底部可拖 sheet | `showSnapSheet` / `PagedSheet` | 按需；本期仅在映射需要处用 |
| **轻提示（14 处 SnackBar 引用）** | `prism.BannerHost` + `BannerHostState` + `BannerLevel` | 顶部出现、`stackedBanners` 控制堆叠；**成功/处理中一律 `BannerLevel.info`（中性）**——`success`（库绿）/`warning`（库橙）禁用（§2.2a）；失败 `error` 级保留；同文案同级别自动合并（库行为，走查确认即可） |
| 上下文菜单 | `prism.ContextMenuRegion` + `PopupMenu` | 长按/右键菜单 |

### 4.7 加载与骨架

| 场景 | 组件 |
|---|---|
| 行内/按钮内加载 | `prism.ActivityIndicator(size:, semanticLabel:)`（20 处 CircularProgressIndicator 全换，semanticLabel 必填） |
| 页面首载 | `prism.ActivityIndicator.page()` |
| 确定进度（下载、生成） | `prism.LinearProgressIndicator(value:)`；不确定态 `value: null` |
| 顶栏细进度条 | `prism.LoadingBar(active:)`（不占布局，覆盖在内容上方） |
| 骨架占位 | `prism.SkeletonText` / `SkeletonPill`（列表首载占位优于转圈） |

### 4.8 徽章（自组，M6）

| 形态 | 组件 | 约定 |
|---|---|---|
| 元数据小标签 | `prism.MetaChip(label:)` | 非交互：时长、条数、日期 |
| 语义状态徽章 | `prism.TonalChip(label:, color:, foregroundColor:)` | **状态色语义的唯一下沉点（显式传色，§2.2a）**：待确认=蓝（primary 族）、处理中=青灰 0xFF97A1B2、已确认正事=青瓷 0xFF8FBBA9、最近删除=dangerInk 0xFF945151；色值显式传，**不取 ColorSchemeExtension**（success 库绿/warning 库橙/destructive iOS 红） |
| 可选/可删标签 | `prism.Chip(label:, selected:, onDeleted:)` | 过滤胶囊、可移除标签 |
| 导航计数角标 | glyph 上叠自绘小角标 | 9 处 Material Badge 引用替换（实际计数角标 1 处在 adaptive_scaffold，其余为 ProtocolBadge/LiveBadge/StatusBadge/TriageBadge 自绘徽章走 §4.8 其他行处置）：`SidebarDestination`/dock destination 的 glyph 外叠小型 Container（dangerInk 底 + 白字，≥2 显示「9+」）；角标尺寸随 textScaler 不撑破导航项 |
| 旧自绘徽章 | StatusBadge / TriageBadge 重写 | 内部改用 MetaChip/TonalChip 实现，对外 API 不变，页面迁移零改动 |

### 4.9 保留自绘（换 Prism token，不换实现）

| 自绘件 | 保留理由 | token 换法 |
|---|---|---|
| 日历面板（calendar_panel.dart） | 库内无日历组件 | 描边/选中/今日色走品牌色明暗配对（选中=recordingDeep 实心+recordingOn 白字、今日=亮色 recordingInk/暗色 recording 描边、确认日=jade 族显式传色）；星期缩写/月年格式走自有 ARB 或 intl DateFormat（MaterialLocalizations 清零前提） |
| 实时波形（live_waveform.dart） | 48 柱电平，无对应物 | 柱色=蓝（recording 族），静默柱=onSurfaceVariant 淡化档 |
| 说话人时间轴（speaker_timeline.dart） | 无对应物 | 色带用 speakerPalette 五色（原样保留），文字用 AppTextStyle |
| EchoStepper 步进器 | 无对应物 | 描边/禁用态走 outline/onSurfaceVariant |

### 4.10 保留外库（显式接线）

- **gpt_markdown**：Prism 树下无 Material Theme 祖先，**必须用其样式表机制显式配色**（标题/正文/代码块/链接/引用逐项接到 Prism ColorScheme 与 AppTextStyle），否则落紫色 M3 回落主题——总结页迁移块必验项（M5）。衬线正文样式在这里落地（Noto Serif SC）。
- **lucide 图标**：55 个内容图标照用（应用语义图标）；Prism `Glyphs`（20 个静态符号）只用于库内控件自带符号与导航结构图标。两轨并存，不互译。

## 5. 玻璃使用边界

### 5.1 用玻璃（浮起来的东西）

| 表面 | 说明 |
|---|---|
| Android 浮动 `NavigationDock` | 唯一常驻玻璃；`dockShadows` 阴影随配色亮度 |
| **HUD 子窗** | 玻璃 pane（固定暗色 + 固定 standard 档）——透明窗采不到桌面壁纸，无真模糊，壁纸经半透明 tint 透出；可读性以玻璃 tint 为准（档位对照走设置页「玻璃档位」行，即时生效） |
| `AlertDialog` / `showFloatingDialog` | 库内 alert 样式自带玻璃 |
| `PopupMenu`（PopupMenuCard） | 菜单卡玻璃（含自组下拉的菜单层） |
| Banner | 顶部轻提示玻璃 |
| 浮动 sheet / showFormSheet 移动态 | 浮层玻璃 |

### 5.2 不用玻璃（固定表面，慎用区）

| 表面 | 原因 |
|---|---|
| 桌面 NavigationSidebar | 固定表面；玻璃对静态侧栏只有成本没有收益 |
| 页面背景、Card、行式列表 | 内容层玻璃会毁掉可读性；玻璃只给浮层 |
| 日历面板、录音状态卡、波形 | 自绘件贴 token 即可，不裹玻璃 |
| 固定底栏 NavigationBar（回退形态） | docked 形态玻璃折射本就有限（RESEARCH 实现备注） |

### 5.3 验收注意（动画收尾闪烁，M7）

- FlClash #3077/#3080 同类风险：**每个弹窗/菜单/Banner 走查时专门盯动画最后一帧**——玻璃闪烁、外框消失、缺收起过渡都记缺陷。
- 出现时处置顺序：① 记录（哪个弹层、明暗、档位）；② 该弹层局部关玻璃兜底（`prism.LiquidGlassScope(enabled: false, ...)` 包裹该弹层子树）；③ 不许带闪烁合并。
- 降级链走查：`isShaderFilterSupported=false` 或 shader 加载失败 → 「只磨砂不折射」，确认降级观感可接受、无报错（M1）。
- Android 真机专项：玻璃开启（standard）下稳定性走查，Adreno Vulkan 前科（M2 必验项）；异常时建议用户改回关。

## 6. 大字号 / 明暗 / 无障碍验收要点

- **textScaler 2.0**：每个迁移块必跑（旧口径沿用）。重点盯：行式列表 trailing 不被挤换行、SegmentedControl 标签省略而非溢出、弹窗按钮横排转纵排、自组下拉锚点行不撑破。溢出先自查布局，库内缺陷记 issue 并本地绕过（限高/换组件），不许带溢出合并（M8）。
- **应用级文字大小 × 系统缩放叠加**：设置「文字大小」改 `PrismApp.textScale`；最坏组合（应用最大档 × textScaler 2.0）必须跑一遍；改动即时生效、持久化重启保持。
- **明暗**：每块明暗各跑一遍（M12）；明暗切换观察 Prism ThemeCrossFade 淡入淡出正常；页面取色若出现旧 EchoPalette 残留（取到空值或旧色）按缺陷处理。暗色下 `toPureBlack` 不启用（夜墨底保留）。
- **对比度**：正文 AA（4.5:1）；蓝 0xFF3B82F6 在亮色暖纸底上只有 3.2:1——**亮色下的蓝文本/图标一律用 Ink 档（0xFF1D4ED8）**，实心底上才用蓝本色（白字为正文级时实心底换 recordingDeep 0xFF2F6BD8，白字 5.0:1）；暗色下 TextButton 主要落点是弹窗（block 表面 0x2F323C）与卡片（card 表面 0x22262F），蓝文本一律用 recordingInkDark（0xFF60A5FA，对 card 5.96:1、对 block 5.03:1 ≥4.5:1）——「recording 本色对夜墨底 5.2:1 / 对图标墨黑底 4.7:1」只适用 scaffold 夜墨与菜单栏图标两个固定表面，不构成按钮落点达标依据（换蓝复检 P2）；青瓷文本亮色下用 jadeDeep（0xFF477462）。
- **语义与键盘**：Switch/ActivityIndicator/Slider 必须给 semanticLabel 或确认库内默认语义；焦点环（FocusRing）可见；「减少动态效果」开启时玻璃与动效的表现列入走查（ActivityIndicator/骨架停止动画属预期）。
- **可点击区域** ≥44×44；桌面密度 compact 下也要保住触控下限。

## 7. 混排期约定（过渡）

- 壳（侧栏/底栏/主题/弹层宿主）先 Prism，未迁移页面仍 Material 正常渲染（GlobalMaterialLocalizations 过渡期保留）。
- Material 页 ↔ Prism 页转场不一致是已知观感代价，**不作为缺陷记录**，按块消失。
- 混排期出现的同名类冲突一律 `prism.` 前缀解决，不写适配层。
