# Prism 验收样张页 · 实现规格书（showcase-spec.md）

> 给 loop-dev：在 `apps/today_echo/lib/ui/` 内实现一个「Prism 验收样张页」，把迁移涉及的全部界面形态放进一页（可滚动长页），作为后续每个迁移块的走查对照基准。
> 依据：本轮 `UI.md`（Prism 界面规范）、`PRODUCT.md` 第 4 环「建样张」、RESEARCH.md 组件映射。
> **入口**：仅调试入口（debug 侧栏项或快捷键），不进用户导航。页面本身是 Prism 页，随根切换步（第 3 环）第一时间建好。
> **硬约束**：页面只用 prism_ui + 自绘保留件；不 import material.dart（样张页是清零后的形态基准，混排期若必须过渡可临时例外，但清零步必须归零）。

## 0. 页面骨架

- 根：`prism.PrismScaffold` + `ScaffoldBar` 包 `prism.AppBar`，标题「Prism 验收样张」。
- 正文：`prism.PrismListView`（长页懒加载，本身也验证列表形态）。
- 顶部固定一条 `prism.LoadingBar(active:)`（页面骨架层，不占布局）——样张页自带一条常显/可切换的加载条形态。
- 每个区块用 `prism.generateSection(title:, items:, footer:)` 组织，区块标题即下方编号名称，footer 写一句该区块的验收要点（走查时直接照着念）。
- 区块顺序按本文编号；每区块之间自然滚动分隔，无页内 Tab。

## 1. 列表行区（对应迁移最高频形态）

| # | 放什么 | 组件与参数 | 验收看什么 |
|---|---|---|---|
| 1.1 | 标准装饰行 ×4（首/中/中/尾，验证首尾圆角与分隔线联动） | `prism.DecorationListItem(title:, subtitle:, leading:, trailing:, onPressed:)`，首行带 leading glyph，尾行 trailing 放 `MetaChip` | 按压任一行：本行高亮 + 相邻分隔线联动消失；首尾行圆角正确；textScaler 2.0 下 subtitle 折行不溢出 |
| 1.2 | 纯布局行（左右分置，旧 SplitRow 对照形态） | `prism.ListRow(title:, trailing:)`，trailing 放 `prism.Switch`（设置行形态）与 `Text('值', style: footnote)` 各一行 | 左右两端对齐、不折行；textScaler 2.0 下 trailing 至少保留约半行空间（ListRow 文档约定）；确认 Wrap+spaceBetween 的旧坑不出现 |
| 1.3 | 可选中行 | `DecorationListItem(isSelected: true)` 一行 + false 一行 | 选中态样式区分明显；语义树中选中状态可读 |
| 1.4 | 多行侧内容行 | `ListRow(alignment: ListRowAlignment.top)`，subtitle 两行长中文 | 顶部对齐正确，行高随内容增长 |
| 1.5 | 空状态 | `prism.NullStatus(illustration: EmptyIllustration(type: ...), label: '今天还没有录音', description: ..., action: TextButton)` 嵌在区块内 | 插画/标题/说明/按钮错落入场；高度 <560 时用小插画；文案是产品语气不是技术词 |

## 2. 卡片区

| # | 放什么 | 组件与参数 | 验收看什么 |
|---|---|---|---|
| 2.1 | 可按压卡片（片段卡形态） | `prism.Card(onPressed:, padding: EdgeInsets.all(12))`，内放标题 + 两行摘要 + 底部一排 `TonalChip` | 按压有 Prism 表面反馈（非 Material ripple）；textScaler 2.0 不破版 |
| 2.2 | 选中卡 / 错误卡 | `Card(isSelected: true, fillsSelection: true)`、`Card(isError: true)` 各一 | 选中用主色填充、错误用错误容器色+错误边框，色都来自 scheme 语义角色 |
| 2.3 | 录音状态卡形态（深底） | Card + 深色 SurfaceLevel 子树，内放蓝色录制点（自绘圆点，recording 色）+ 等宽计时文本（JetBrains Mono） | 墨黑底观感与旧版相当；蓝点在深底上对比达标；等宽数字不跳动 |
| 2.4 | 表面层级对照 | `SurfaceLevel` page/card/block/inset 四小色块一排 | 暗色下逐级抬亮可见；亮色下分层靠描边不发灰 |

## 3. 表单与控件区

| # | 放什么 | 组件与参数 | 验收看什么 |
|---|---|---|---|
| 3.1 | 文本输入 ×2 | `prism.TextField(decoration: prism.InputDecoration(hintText:))` 单行 + `maxLines: 4, maxLength: 280` 多行（带计数） | 提示文案中文；聚焦边框为 Prism 样式；计数器位置正常；禁用态一行（enabled: false） |
| 3.2 | 搜索框 | `prism.SearchField(hintText: '搜索记录')`，输入文字后出现清除按钮 | 清除按钮点击清空并回调；键盘动作 search；无结果提示文案来自 UiLocalizations.noSearchResults 的映射（中文） |
| 3.3 | 密钥输入 | `prism.SecretTextFormField` | 显示/隐藏切换正常（UiLocalizations showPassword/hidePassword 中文） |
| 3.4 | 开关 ×2 | `prism.Switch(value:, onChanged:, semanticLabel: '…')` 开/关各一 + 禁用一个 | 轨道 52×32、点击与拖动都能切换；semanticLabel 进语义树；玻璃作用域内按压拇指有镜片效果（玻璃开档时看） |
| 3.5 | 滑条 | `prism.Slider(min: 0, max: 100, divisions: 20, label:)` | 拖动吸附 20 档；激活时标签气泡显示；读屏百分比语义；键盘左右步进 |
| 3.6 | 分段控制 | `prism.SegmentedControl<String>(segments: [('day','日'),('week','周'),('month','月')])` | 高度固定 44；点击切换滑块动画；textScaler 2.0 下标签省略不溢出 |
| 3.7 | 复选框 | `prism.Checkbox(value:)` 三态（true/false/null） | 混合态可点击并在三态间正确流转 |
| 3.8 | **自组下拉（M6 关键形态）** | `prism.PopupAnchor` 锚定一行 `ListRow`（title「接收目标」，trailing 当前值 + `icons.Glyphs.caretDown`），菜单 `prism.PopupMenu(items: [PopupMenuItem×4, 分组 PopupMenuSection])` | 复刻 settings_sections.dart 飞书接收目标场景：4 个选项（open_id/user_id/chat_id/email）、当前值勾选态、选择后锚点行文字经 `PopupValueText` 动画更新；菜单展开/收起**盯最后一帧无闪烁**（M7 专项）；Escape 逐级关闭 |
| 3.9 | 按钮全家福 | `FilledButton` / `TonalButton(glyph:)` / `OutlinedButton` / `TextButton.icon` / `IconButton` / `TonalButtonGroup` 各一，另加禁用态各一 | 主次层级一眼可辨；禁用态对比度下降但不消失；点击区域 ≥44×44 |
| 3.10 | 提示气泡 | `prism.Tooltip`（桌面悬停）+ `TooltipText`（截断文本长按） | 悬停出泡、内容完整可读；移动端长按路径也要验 |

## 4. 徽章区（M6 自组形态对照）

| # | 放什么 | 组件与参数 | 验收看什么 |
|---|---|---|---|
| 4.1 | 元数据标签 | `prism.MetaChip('3 分钟')`、`MetaChip('12 条')` | 非交互、caption 字号、单行省略 |
| 4.2 | 三分类状态徽章（TriageBadge 新形态） | `TonalChip` 五枚：待确认（primaryContainer）、处理中（青灰显式色）、已确认·正事（青瓷显式色）、最近删除（dangerInk 显式色）、录制中（recordingDeep 实心底 + 白字） | **语义必须与旧 TriageBadge 一致**（蓝=需动手、青瓷=已确认、青灰=处理中、红=删除）；色全部取自 scheme 语义角色或 §2.2a 显式色，代码里无裸色值；明暗两套下文字对比达标（实心底的正文级白字用 recordingDeep 5.0:1） |
| 4.3 | 处理状态徽章（StatusBadge 新形态） | MetaChip（待处理/已降噪）+ TonalChip（已转写=primaryContainer、失败=destructive） | 同上语义检查 |
| 4.4 | 可选/可删标签 | `prism.Chip(label:, selected:, onPressed:)` + `Chip(onDeleted:)` | 选中填色、删除图标优先于点击 |
| 4.5 | 导航计数角标 | 一个 glyph（lucide 图标）叠自绘小角标：数字 1、数字 9+、无角标三种 | 角标用 destructive 底白字；textScaler 2.0 下不撑破导航项；「9+」截断正确 |

## 5. 弹窗与轻提示区（每格一个触发按钮）

| # | 放什么 | 组件与参数 | 验收看什么 |
|---|---|---|---|
| 5.1 | 普通确认弹窗 | 按钮 → `showFloatingDialog` + `AlertDialog(title:, child:, actions: [取消 TextButton, 确认 FilledButton])` | 打开/关闭**动画最后一帧无闪烁无外框消失**（M7 专项，逐个盯）；点遮罩返回 null；UiLocalizations.close 作 barrier 标签 |
| 5.2 | 危险确认弹窗 | 按钮 → AlertDialog(`destructive: true`)，文案复刻「彻底删除」二次确认 | 最后一个操作呈危险色（destructive 语义）；语义与旧弹窗一致 |
| 5.3 | 宽屏表单弹窗 | 按钮 → `showFormSheet`（内放一节表单行） | 宽屏居中表单卡、移动端变底部 sheet（跨断点重开行为）；弹窗内 textScaler 2.0 不溢出 |
| 5.4 | 侧边 sheet | 按钮 → `showModalSideSheet` | 拖动返回、点遮罩关闭、遮罩语义 |
| 5.5 | Banner 四级 | 四个按钮 → `BannerHostState.show`（info/success/warning/error 各一条） | 从顶部出现、颜色对应四级语义（success=青瓷观感、warning=青灰观感）；自动消失时长按级别；多条连点可堆叠（`stackedBanners` 开时）；同文案合并 |
| 5.6 | 上下文菜单 | 一块内容包 `ContextMenuRegion` + PopupMenu | 长按/右键弹出、分组与危险项着色、收起动画最后一帧 |

## 6. 加载与骨架区

| # | 放什么 | 组件与参数 | 验收看什么 |
|---|---|---|---|
| 6.1 | 行内加载弧 | `prism.ActivityIndicator(size: 20, semanticLabel: '正在加载')` | 与图标尺寸一致；semanticLabel 进语义树 |
| 6.2 | 页面级加载 | `prism.ActivityIndicator.page()` | 空状态插画尺寸的 80% |
| 6.3 | 确定进度条 | `LinearProgressIndicator(value: 0.6)` + 不确定态 `value: null` 一条 | 百分比语义；不确定态双段动画 |
| 6.4 | 骨架占位 | 一行假列表行用 `SkeletonText` ×2 + `SkeletonPill` | 呼吸相位同步；减少动态效果时静止 |
| 6.5 | 顶栏加载条 | 页面骨架的 `LoadingBar`，本区一个开关按钮控制 active | 进入 240ms/退出 200ms 过渡；不占布局、覆盖在内容上方、忽略指针 |

## 7. 自绘保留件区（换 token 后的形态基准）

| # | 放什么 | 说明 | 验收看什么 |
|---|---|---|---|
| 7.1 | 日历面板（缩小版） | 现有 calendar_panel 自绘 Grid 迁移后形态：选中日=recordingDeep 实心 + 白字、今日=蓝描边（亮色 recordingInk）、有录音日=青瓷点标；星期缩写/月年来自 ARB/intl | 星期/月名显示中文（中英各验一次，M11）；无 MaterialLocalizations 依赖；明暗正常 |
| 7.2 | 实时波形（静帧样本） | live_waveform 自绘 48 柱：活跃柱=蓝、静默柱=onSurfaceVariant 淡化 | 蓝色语义正确（只在录制相关出现）；柱高不等不溢出容器 |
| 7.3 | 说话人时间轴（样本） | speaker_timeline 自绘：speakerPalette 五色循环色带 + 标签 | 五色低饱和不抢状态色；标签用 AppTextStyle；textScaler 2.0 不重叠 |
| 7.4 | 步进器 | EchoStepper 换 Prism token：描边=outline、禁用=onSurfaceVariant | 加减可用、边界禁用态正确、焦点环可见 |

## 8. 玻璃对照区（样张页的核心价值）

| # | 放什么 | 说明 | 验收看什么 |
|---|---|---|---|
| 8.1 | 玻璃开/关并排对照 | 左：子树包 `LiquidGlassScope(enabled: true, quality: standard)` + `LiquidGlassHost`，内放一张玻璃 pane 卡（`LiquidGlass(style: LiquidGlassStyle.regular(scheme))`）叠在彩色样本图上；右：同布局 `enabled: false` | 开侧可见霜化/折射/边缘亮线；关侧为平面卡片；两侧内容完全一致（证明玻璃只是质感差异不是布局差异） |
| 8.2 | ultra 档对照 | 同 8.1 但 quality: ultra 一枚 | 与 standard 的分色/光学差异可见；作为设置三档的视觉基准 |
| 8.3 | 玻璃控件 | 玻璃作用域内放一枚 `prism.Switch`，按压观察拇指镜片效果 | 镜片效果只在玻璃开档出现；关档无异常 |
| 8.4 | 降级说明位 | 一行 caption 说明：设备不支持 shader 时此处自动呈「只磨砂不折射」 | 走查时对照 M1：降级无报错、观感可接受 |

> 注意：样张页内的玻璃对照是**局部 scope 演示**；全局档位仍由设置三档控制 `PrismApp.liquidGlass`（默认双端 standard，拍板 2），两者不冲突（对照区自管 scope——`LiquidGlassScope.quality` 不传时库默认 ultra，8.1/8.2 各自显式传 standard/ultra；其余区块跟随全局档位）。

## 9. 明暗与文字缩放对照说明（不是区块，是走查规程）

样张页本身不并排渲染明暗两套（单引擎单主题），明暗对照走**同一页面两遍**：

1. 明色跑一遍全部区块 → 记录截图；
2. 切暗色（系统或 themeMode）再跑一遍 → 逐区块对照：蓝/青瓷/青灰/危险四组语义色两套下都可读（亮色蓝文本用 Ink 档 0xFF1D4ED8、青瓷文本用 0xFF477462）；
3. textScaler 2.0 再跑一遍 → 逐区块确认无溢出无破相（重点：1.2 分置行、3.6 分段、3.8 下拉锚点、4.5 角标、5.x 每个弹窗）;
4. 「文字大小」设置最坏组合：应用最大档 × textScaler 2.0 跑第 3 步同路径；
5. 玻璃三档（关/标准/超清）各跑一遍第 5、8 区，弹窗/菜单逐个盯动画最后一帧。

每条走查结果记录到轮目录 WALKTHROUGH.md，后续每个迁移块的验收记录引用「样张页 §N」作为对照基准。

## 10. 实现备注

- 假数据用真实产品语境：片段标题「周会讨论」「散步时的想法」、时长「3 分钟」、日期「11 月 23 日」——不出现 lorem、test、组件英文名。
- 样张页代码集中一个目录（建议 `lib/ui/showcase/`），便于清零步整体 grep 与最终处置（是否保留由总指挥定，默认随调试入口存活）。
- 全部可交互控件给 semanticLabel 或确认库内默认语义；键盘可达（Tab 遍历顺序合理、焦点环可见）。
- 区块 footer 的验收要点文案直接抄本文各表「验收看什么」列的短句，走查时照读。
