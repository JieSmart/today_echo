# UI.md — shadcn 中性界面规范（shadcn-restyle 轮）

- 日期：2026-12-03
- 适用：macOS + Android（`apps/today_echo` 全量界面）
- 视觉基调：纯 shadcn 中性（zinc），**无蓝**；唯一彩色是 destructive 红（只给删除与错误）
- 技术底座：`shadcn_ui 0.61.2` + `material_ui ^1.11.1`，`gpt_markdown ^1.4.1`
- 展示稿：`prototype/design-system.html`（单页、无外链，亮暗可切）
- 自检：`walkthrough/design-system/`（截图 + 检查结果见 §9）

本文是本轮界面的唯一视觉规范。与 `docs/DESIGN.md`、`docs/PRODUCT.md` 冲突处按本轮用户拍板执行，冲突清单与回写要求在 §8。

---

## 0. 本轮已定决策（逐条可验收）

| # | 决策 | 落地口径 |
|---|---|---|
| D1 | **删除「玻璃档位」设置，设置 → 外观只留「文字大小」** | `glassModeProvider` / `GlassMode` / `liquidGlass` 驱动整体移除（不是只隐藏设置行）；`config/ui_prefs.json` 里旧 `glass` 键（值 `off` / `standard` / `ultra`）读取时忽略、下次写入只写 `textScale` 自然丢弃，不阻断启动。HUD 原生 `NSVisualEffectView` 不是设置项，不受影响。 |
| D2 | **搜索片段标题改无衬线；日历月标题保留衬线** | 搜索结果里的片段标题用无衬线 16 / 22 · 500；日历面板的「2026年12月」月/年标题用 Noto Serif SC 15 / 22 · 600。衬线不再进入搜索列表。 |
| D3 | **HUD 文字大小固定，不接应用级偏好** | HUD 子窗按 1.0 基准排 270×270，忽略应用级「文字大小」与系统 textScaler；主窗照常缩放。写入验收口径与 BACKLOG（HUD 若未来要缩放，先解决固定窗与多行滚动字幕的溢出，再开）。 |
| D4 | **待确认角标改中性** | 侧栏 / dock 的「待确认」计数角标用中性反色（primary 底 + primaryForeground 字），不用红；红只给最近删除、失败、彻底删除与危险确认。 |

另有两项沿用本轮大方向，不再单列：蓝色全部移除；青瓷 / 青灰 / 说话人五色全部退役。

---

## 1. 定位与气质

**产品**：全天自动录音、本机处理、按任务意义归置、点击才总结的声音日记。唯一用户是作者本人（非技术中文用户）。

**使用场景**：

- **白天 · 工位**：MacBook 常亮、人离麦 1–3 米，界面大部分时间只是背景；开会时瞥一眼，确认「在听」。
- **晚上 · 回看**：点一次「总结今天」，读一段衬线排版的当日回响；没点就没有请求。
- **随身 · 手机**：装在口袋里也在听；单手用底部 dock 切换五个页面。

**三个气质关键词**：

1. **安静**——不打扰是产品原则（PRODUCT 原则 4）。界面不靠颜色喊叫：状态是一个点、一行字、一个形状，动效只解释机器在做什么。
2. **可信**——数字等宽、进度真实、隐私去向画得出来；失败留在原地给下一步。用户要相信「它真的在听，也只在这台机器上」。
3. **克制**——颜色是证据不是装饰。整份界面只有一块墨（录音中的状态卡）是重的；其余靠间距、描边、字重分层。

**大胆只花在一处**：`ink` 墨块。录音状态卡、品牌标记用同一块墨；除此之外没有第二个重色面。

**反套路自检**：不做玻璃拟态、不做渐变、不做彩色数据可视化、不做大圆角卡片堆叠、不做装饰性图标墙。界面像一张干净的纸，状态像纸上的墨点。

---

## 2. 设计计划

### 2.1 主题接线（落地位置：`apps/today_echo/lib/ui/theme/theme.dart`）

`ShadThemeData` 单一收口，`ShadApp` 同时注册亮暗两套，`themeMode: ThemeMode.system`（App 内不提供亮暗开关，展示稿的切换只是预览工具）。

```dart
ShadThemeData(
  brightness: <light|dark>,
  colorScheme: <EchoTokens.scheme(brightness)>, // ShadColorScheme，字段见 §2.2
  radius: BorderRadius.circular(6),
  textTheme: ShadTextTheme(
    family: 'packages/shadcn_ui/Geist', // shadcn_ui 内置 Geist，无需新增资产
    p: ...copyWith(fontFamilyFallback: EchoFonts.sansFallback),
    // h1Large/h1/h2/h3/h4/lead/large/small/muted 同法接 CJK 回退
  ),
  // 组件槽位按 §4 覆写
)
```

必须覆写的库默认值（否则出现蓝色 / 不合口径的尺寸）：

| 位置 | 库默认 | 本轮值 |
|---|---|---|
| `colorScheme.selection` | 亮 `#B4D7FF` / 暗 `#355172`（蓝） | 亮 `#D4D4D8` / 暗 `#3F3F46`（`ShadColorScheme` 构造参数显式传） |
| `colorScheme.input` | 亮 `#E4E4E7` / 暗 `#27272A` | 亮 `#8B8B93` / 暗 `#71717A`（表单控件边界 3:1） |
| `colorScheme.mutedForeground` | 亮 `#71717A`（压在 muted 底仅 4.40:1） | 亮 `#6B6B73`（4.81:1） |
| `colorScheme.destructive` / `destructiveForeground` | `#EF4444` / `#FAFAFA`（白字仅 3.6:1） | 亮 `#DC2626` / `#FAFAFA`；暗 `#F87171` / `#18181B` |
| `cardTheme.shadows` | `ShadShadows.sm` | `null`（卡片不投影，层级靠描边） |
| `inputTheme.style` | `muted`（14px） | 15 / 22 · 400，输入文字用正文尺寸 |
| `switchTheme.uncheckedTrackColor` | `input` | `muted` + 1px `input` 描边（保持轻，同时 3:1 可辨） |

`ShadColorScheme.custom` 承载 5 个自定义 token（`ink` / `inkForeground` / `inkMuted` / `inkBorder` / `destructiveInk`），页面只经 `EchoTokens` 读取。

> `shadcn_ui` 依赖 `material_ui`，但**页面代码不 import Material 控件**；仅 `ThemeMode` 等类型允许从 `material_ui` 取。`gpt_markdown 1.4.1` 必须用显式主题接线（`GptMarkdownTheme` 接标题 / 代码 / 链接 / 引用 / 表格 / checkbox / alert，正文衬线），否则落回 Material 回落主题（紫/蓝）。1.4.1 的 `GptMarkdownThemeData` 没有正文槽位，正文基准样式另经 `GptMarkdown(style:)` 传入。

### 2.2 颜色 token（具名、精确值）

`ShadColorScheme` 字段（与 shadcn 命名一致）：

| Token | 亮色 | 暗色 | 用途 |
|---|---|---|---|
| `background` | `#FFFFFF` | `#09090B` | 页面底色、输入框底、弹层内底 |
| `foreground` | `#09090B` | `#FAFAFA` | 正文、图标、主文字 |
| `card` | `#FFFFFF` | `#09090B` | 卡片 / 分组容器表面（靠 `border` 区分） |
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
| `ring` | `#18181B` | `#D4D4D8` | 焦点环 2px |
| `destructive` | `#DC2626` | `#F87171` | 危险实心底（按钮 / 最小错误标签） |
| `destructiveForeground` | `#FAFAFA` | `#18181B` | 危险实心底上的文字 |
| `selection` | `#D4D4D8` | `#3F3F46` | 文本选中底（必须覆写库默认蓝） |

`custom` 扩展：

| Token | 亮色 | 暗色 | 用途 |
|---|---|---|---|
| `ink` | `#18181B` | `#18181B` | 录音状态卡、品牌标记（亮暗同值） |
| `inkForeground` | `#FAFAFA` | `#FAFAFA` | 墨块上的主文字 |
| `inkMuted` | `#A1A1AA` | `#A1A1AA` | 墨块上的次要文字（6.91:1） |
| `inkBorder` | `rgba(250,250,250,.12)` | 同左 | 墨块 / HUD 的 1px 描边 |
| `destructiveInk` | `#B91C1C` | `#FCA5A5` | 危险**文字**档（白底 6.47:1 / 夜底 10.5:1） |

说话人五级灰（静态常量 `EchoTokens.speakerInk`，不进 `custom`）：

| 序 | 亮色 | 暗色 |
|---|---|---|
| 1 | `#09090B` | `#FAFAFA` |
| 2 | `#27272A` | `#E4E4E7` |
| 3 | `#3F3F46` | `#D4D4D8` |
| 4 | `#52525B` | `#A1A1AA` |
| 5 | `#6B6B73` | `#8B8B93` |

全部 ≥4.5:1；不再用色相区分说话人。

### 2.3 圆角、边框、阴影、间距

| 类别 | 值 | 用法 |
|---|---|---|
| 圆角 `sm` | 4 | 菜单项、小标签内块、复选框 |
| 圆角 `base` | 6 | 按钮、输入框、下拉触发、侧栏项、分段项 |
| 圆角 `md` | 8 | 卡片、分组、对话框、popover、toast、设置弹窗 |
| 圆角 `lg` | 12 | 移动端 sheet 顶部 |
| 圆角 `dock` | 16 | 浮动 dock、HUD 内容块（与原生玻璃层同 16，避免四角露出玻璃条） |
| 圆角 `full` | 9999 | 徽章、状态胶囊、进度、圆点、开关 |
| 边框 | 1px | 卡片 / 分组用 `border`；表单控件用 `input`；焦点用 2px `ring` + 2px 间距 |
| 阴影 `sm` | `0 1px 2px 0 rgba(9,9,11,.06)` | 分段选中块 |
| 阴影 `md` | `0 4px 12px -2px rgba(9,9,11,.10), 0 1px 2px 0 rgba(9,9,11,.06)` | 菜单、toast |
| 阴影 `lg` | `0 16px 40px -8px rgba(9,9,11,.18), 0 2px 6px 0 rgba(9,9,11,.08)` | 对话框、设置弹窗、dock |
| 暗色阴影 | 上述 alpha 换黑（.5 / .6 / .75），并依赖 `border` 保持边界 | — |

间距刻度：4 / 8 / 12 / 16 / 24 / 32。规则：组内 8，组间 ≥16（至少 2×），页面区段 24–32，章节 56。页面与卡片不加投影。

### 2.4 字体角色与十三档映射

**三副面孔**：

| 角色 | 字体族 | 用在哪 |
|---|---|---|
| 无衬线 | Geist（shadcn_ui 内置）+ `PingFang SC` / `Noto Sans SC` / `Noto Sans CJK SC` 回退 | 界面、正文、按钮、列表、搜索片段标题 |
| 衬线 | Noto Serif SC（资产已注册）+ `Songti SC` / `serif` 回退 | 品牌名（15 w600）、页面大标题（24 / 32 w600）、今天页日期头、周总结标题（22 w600）、日历月/年标题（15 / 22 w600）、总结 Markdown 正文（16 / 29） |
| 等宽 | JetBrains Mono（资产已注册）+ tabularFigures | 计时、时间戳、计数、剩余空间、进度字节、模型体积 |

`EchoTextStyle` 十三档（语义与旧 `AppTextStyle` 一致，字号按无衬线 UI 重排；`letterSpacing: 0`，中文不设负字距）：

| # | Token | 字号 / 行高 | 字重 | 字体 | shadcn 基底 | 典型用途 |
|---|---|---|---|---|---|---|
| 1 | `display` | 40 / 48 | 600 | 无衬线 | `h1Large` 48 定制 | 预留（当前无消费点） |
| 2 | `largeTitle` | 34 / 42 | 600 | 无衬线 | `h1` 36 定制 | 引导页大标题 |
| 3 | `title1` | 28 / 36 | 600 | 无衬线 | `h2` 30 定制 | 子页标题（片段详情） |
| 4 | `pageTitle` | 24 / 32 | 600 | **衬线** | `h3` 24 | 页面大标题、今天日期头 |
| 5 | `title2` | 22 / 30 | 600 | 无衬线 | 定制（`h3` 降一档） | 区块标题、周总结标题（衬线变体） |
| 6 | `title3` | 20 / 28 | 600 | 无衬线 | `h4` 20 | 卡片标题、模型档位名 |
| 7 | `headline` | 18 / 26 | 600 | 无衬线 | `large` 18 定制行高 | 强调行标题 |
| 8 | `body` | 16 / 26 | 400 | 无衬线 | `p` 16 / 28 定制 | 正文、行标题（41 处消费点） |
| 9 | `callout` | 15 / 22 | 400 | 无衬线 | 定制（`p` 降一档） | 次要正文、说明 |
| 10 | `subheadline` | 14 / 20 | 500 | 无衬线 | `small` 14 定制行高 | 按钮标签、行尾值 |
| 11 | `footnote` | 13 / 18 | 400 | 无衬线 | `muted` 14 降一档 | 元数据、帮助文字 |
| 12 | `caption1` | 12 / 16 | 400 | 无衬线 | 定制 | 徽章外的小字、计数说明 |
| 13 | `caption2` | 11 / 15 | 500 | 无衬线 | 定制 | 眉标、导航标签、10.5–11 的最小字 |

规则：

- 正文最小 15；`caption1/2` 只做元数据，不承载唯一信息。
- 页面大标题只在窄屏（dock 形态）出现；桌面侧栏已高亮当前页，不再复述（沿用 2026-11-24 文案冗余审计）。
- 所有会变的数字必须 `mono + tabularFigures`：今天页时钟列与计时、搜索命中时间戳、设置页数值、连续记录天数、模型体积/百分比、HUD 计时、日历数字、周打点计数。
- 搜索片段标题按 D2 用无衬线 16 / 22 · 500（单行省略），不继承衬线。

### 2.5 无蓝之后，状态靠什么

**四个形状信号 + 一个颜色信号**：

1. **实心点**（8–10px；HUD 录制中呼吸 1.8s，状态卡常亮）＝ 正在发生。
2. **空心环**（1.5px 描边）＝ 待命（在监听，还没在录）。
3. **条纹 / 扫光**（3 根 2px 竖条依次起伏，或不确定进度条）＝ 机器在忙。
4. **实心徽章 + 勾**（浅灰底）＝ 已定论；**描边徽章**＝等你判断。
5. **红**（`destructive` / `destructiveInk`）＝ 删除与失败，只在两处。

---

## 3. 无蓝状态矩阵

### 3.1 状态表

| 状态 | 亮色前景 / 背景 | 暗色前景 / 背景 | 徽章 / 组件变体 | 形状线索 | 对比度 |
|---|---|---|---|---|---|
| **录制中** | `foreground` / `primary`（反色胶囊）；卡内 `inkForeground` / `ink` | 同构：`primaryForeground` / `primary`（白底黑字）；卡内 `inkForeground` / `ink` | `badge-primary` / `chip-primary`；录音状态卡 `ink` 块 | 实心点（HUD 呼吸，状态卡常亮）+ 等宽计时 24；波形白 | 反色 17.0:1；墨块上 16.9:1 |
| **监听中** | `foreground` / `background`，边框 `input`；文案 `mutedForeground` | 同构，边框 `input` | `chip-outline` / `badge-outline` | 空心环（1.5px），不呼吸、不闪 | 正文 19.9 / 19.1；边框 3.38 / 4.12 |
| **处理中** | `foreground` / `background`，边框 `input`；说明 `mutedForeground` | 同构 | `badge-outline` + 三根条纹 | 条纹依次起伏；可配不确定进度条 | 同上；说明 5.28 / 7.76 |
| **待确认** | `foreground` / `background`，边框 `input`；计数 `primary` 底 | 同构 | `badge-outline` + 空心方块 + 中性计数 | 描边 + 空心 = 需要你判断 | 正文 19.9 / 19.1 |
| **已确认** | `secondaryForeground` / `secondary` + check | `secondaryForeground` / `secondary` | `badge-secondary` | 实心浅灰底 + 勾 = 已定论 | 16.1 / 14.3 |
| **已暂停** | `mutedForeground` / `background`，边框 `border` | 同构 | `badge-outline.is-muted` + pause | 描边 + 暂停竖条，静止不呼吸 | 5.28 / 7.76 |
| **已停止（未监听）** | `mutedForeground` / `background`，边框 `border` | 同构 | `badge-outline.is-muted` + stop 方块 | 描边 + 方块，静止；主操作「开始监听」 | 5.28 / 7.76 |
| **最近删除** | `destructiveInk` / `destructive` 10% 淡底，边框 35% | 同构（`#FCA5A5` / 10% `#F87171`） | `badge-destructive` | 红色 + 倒计时（27 天） | 5.54 / 9.47（淡底） |
| **失败** | `destructiveInk` / `background`，边框 35% | 同构 | `badge-destructive` + alert | 红 + 警示图标，留在原地可重试 | 6.47 / 10.5 |

补充：

- **暂停原因**（磁盘 / 权限 / 模型）用 `destructiveInk` 只当「需要处理」的说明文字，不整块铺红；横幅本身是中性卡 + 描边 + 一个出口按钮。
- **最近删除倒计时条**：轨道 `muted`，填充 `destructiveInk`，高 4（不是 8，避免和下载进度混淆）。
- **失败重试入口**：`ghost` + `destructiveInk` 文字按钮「重试」，与错误说明同一行下方。

### 3.2 形状语言（供走查）

| 线索 | 含义 | 实现 |
|---|---|---|
| 实心点（HUD 呼吸） | 正在录 | 8–10px 圆；HUD opacity 1 ↔ .35 / 1.8s，状态卡常亮 |
| 空心环 | 在听，未录 | 8px，1.5px 描边，透明底 |
| 三根条纹 | 机器处理中 | 2px 竖条，scaleY .6 ↔ 1，错峰 0.15s |
| 实心浅灰徽章 + 勾 | 已确认 / 完成 | `secondary` 底 + check 14 |
| 描边 + 空心方块 | 待确认 | `input` 边框 1px，7px 空心方块 |
| 描边 + 暂停竖条 | 已暂停 | `badge-outline.is-muted` + pause 图标 |
| 描边 + 停止方块 | 已停止（未监听） | `badge-outline.is-muted` + stop 图标；主操作「开始监听」 |
| 实心红 / 红字 | 删除与失败 | 只此两处 |

### 3.3 对比度实测（WCAG AA，正文 4.5 / 控件边界 3）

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

## 4. 组件语言

### 4.1 按钮

| 层级 | 组件 | 用途 | 规格 |
|---|---|---|---|
| 主操作（反色） | `ShadButton`（primary） | 每屏至多一个：总结今天、生成本周回响、开始使用 | 高 40 / 内边距 16；`primary` 底；14 · 500 |
| 次级填充 | `ShadButton`（secondary） | 行内区块动作：恢复、重新生成、检查麦克风 | `secondary` 底 |
| 描边 | `ShadButton`（outline） | 表单次级：加载更多、去配置、回放 | 1px `input` 边框，底 `background` |
| 幽灵 | `ShadButton`（ghost） | 弹窗取消、行尾动作、HUD/卡片「结束本段」 | 透明底，悬停 `accent` |
| 链接 | `ShadButton`（link） | 设置内的说明性跳转 | 下划线，`foreground` |
| 危险实心 | `ShadButton`（destructive） | 只在确认弹窗的确认侧（彻底删除） | `destructive` 底 / `destructiveForeground` 字 |
| 危险文字 | `ShadButton`（ghost + 显式 `destructiveInk`） | 行内删除入口「不是正事」「删除这段」 | 不铺红底 |

尺寸：`lg` 44 / 32、`regular` 40 / 16、`sm` 36 / 12、`icon` 40×40。触屏与行内小控件用外层留白把命中区抬到 ≥44×44。焦点 = 2px `ring` + 2px offset。禁用只降不透明度（`disabledOpacity: .5`），保留文案，不换色。生成中：按钮内 14px 细环 + 「生成中…」，不再叠第二个动作。

### 4.2 输入与搜索

- **文本输入** `ShadInput`：高 40，内边距 12 / 8，圆角 6，1px `input` 边框，文字 15 / 22，占位 `mutedForeground`；聚焦外圈 2px `ring`；错误态边框 `destructive` + 下方 12.5 `destructiveInk` 说明。
- **搜索框**：整宽（今天 / 搜索页 max 720），前置 16px search 图标，后置清除按钮；占位「搜索文字稿…」（沿用现有 l10n）；300ms 防抖行为不变。
- **设置项**：行标题 14 · 500 + 控件 + 一行 12.5 说明；开关与滑条必须有可见标签，`semanticLabel` 必填。
- **密码 / 密钥**：显隐切换保留，图标用 Lucide（eye / eye-off），色走 `mutedForeground`。

### 4.3 开关、滑块、分段、选择、步进

| 控件 | 规格 |
|---|---|
| 开关 `ShadSwitch` | 44×24，拇指 20，圆角 full；开 = `primary` 轨道 + `primaryForeground` 拇指；关 = `muted` 轨道 + 1px `input` 描边 + `background` 拇指；`semanticLabel` 必填 |
| 滑块 `ShadSlider` | 轨道 4 `muted`，已选区间 `primary`，拇指 16（2px `primary` 环 + `card` 底）；片段详情按秒吸附（`divisions`），拖动出等宽气泡 |
| 分段 `ShadToggleGroup` | 容器 `muted`、圆角 8、内边距 3；选中项 `card` 底 + 圆角 6 + `shadow-sm` + `foreground`；项高 32–34；标签 13 · 500，放不下就省略 |
| 下拉 / 选择 | 触发高 40、1px `input`、值 14 · 500、尾部 chevron；菜单 `popover` 底、8 圆角、4 内边距、项高 32、圆角 4、悬停 `accent`、选中项尾部 check；分组标题 11 `mutedForeground` |
| 步进器 `EchoStepper` | 保留自绘；高 32，1px `input`，按钮 32×32，值 13 等宽；禁用态 `mutedForeground` |
| 复选 `ShadCheckbox` | 16，圆角 4，未选 1px `input`，选中 `primary` 底 + `primaryForeground` 勾 |

### 4.4 徽章、标签与说话人

| 形态 | 组件 | 规格 |
|---|---|---|
| 语义徽章 | `ShadBadge` 四变体 | 高 22，内边距 10 / 2，圆角 full，12 · 500；`primary`（需要处理的计数）、`secondary`（已定论）、`outline`（进行中）、`destructive`（最近删除 / 失败，10% 淡底 + 35% 边框 + `destructiveInk`；库默认 `destructive` 是实心红，需用 `ShadBadge.raw` 或主题覆写） |
| 状态胶囊 | 自组 `StatusChip` | 高 24–26，内边距 10，full；录制 = 反色胶囊；监听 = `input` 描边；暂停 = `border` 描边 + `mutedForeground` |
| 过滤胶囊 | `ShadToggleGroup` / 自组 | 高 30，full；选中 = `primary` 底；未选 = 1px `input` + `mutedForeground`；数字 11 等宽 |
| 元数据 | 纯文字 | `footnote` 13 `mutedForeground`，中点 `input` 分隔，数字等宽；**不要做成徽章** |
| 计数角标 | 自组 | 18 高，`primary` 底 + `primaryForeground`，11 等宽；≥10 显示 9+ |
| 说话人标签 | 自组 | 2px 竖条 + 「说话人 N」12.5 · 500；五级灰见 §2.2；时间轴色带同五级灰（55% 不透明） |

### 4.5 卡片、列表行、片段卡、录音状态卡

- **分组**：1px `border` + 圆角 8 + `card` 底；组内行之间才用 1px 分隔线，组与组之间只留 ≥24 空间。
- **标准行**：高 ≥56，内边距 12 / 16；左图标 20 `mutedForeground`（可选）；标题 14 · 500；说明 12.5 `mutedForeground`；尾部值 12 等宽 + chevron 16。整行可点。
- **今天时间线**：时钟列 52–56（12.5 等宽 `mutedForeground`）、标题 14 · 500 单行省略、元信息 12、尾部一个状态徽章 + 一个 chevron。行高 ≥60。**（落地修订：今天页实际保留可展开 `ClipCard` 流，见 §11；本条仅作信息密度参考，不再作为验收项。）**
- **片段卡**：`card` + `border` + 圆角 8；头部 14 · 500 + 时长 + 状态；正文 14 / 1.75；播放条（播放键 32、说话人轨道 14、播放头 2px、时间 11 等宽）；操作行最多三个动作，多了收进菜单。
- **录音状态卡（墨块）**：`ink` 底 + 圆角 8 + 内边距 18–20；无边框（暗色下加 `inkBorder`）；8px `inkForeground` 实心点常亮（呼吸只在 HUD）；标题 15 · 600 `inkForeground`；计时 24 等宽右置；波形 3px 柱、gap 3、白色；底部左侧方形停止按钮（白 12% 底）+ 右侧「结束本段」文字按钮（`inkMuted`，悬停 `inkForeground`）。整卡只有一个主开关 + 一个文字动作。
- **LiveClip（录制中置顶）**：表面与普通卡一致（`card` + `border`），只多状态信号：实心点 + 实时计时 + 28px 波形 + 最近 6 行实时字幕（partial `foreground` + 闪烁光标，定稿 `mutedForeground`）。

### 4.6 对话框、菜单、toast

| 场景 | 规格 |
|---|---|
| 确认对话框 | `ShadDialog`：圆角 8，最大宽 512，内边距 24，`shadow-lg`，遮罩 45%（亮）/ 65%（暗）；标题 17 · 600，正文 13.5 `mutedForeground`；动作右对齐，主操作最后 |
| 危险确认 | `ShadDialog.alert`：同上；确认侧 `destructive` 实心，取消 `ghost`；标题写清后果（「文字和音频都会从本机删除，无法恢复」） |
| 菜单 / popover | `popover` 底 + `border` + 圆角 8 + `shadow-md` + 4 内边距；项高 32、圆角 4、悬停 `accent`；选中 check 在尾部 |
| toast（`ShadSonner`） | 顶部居中，`popover` 底 + `border` + `shadow-md`，内边距 12 / 14，13.5；成功 = 中性 check，失败 = `destructiveInk` alert；3s 自动消失；桌面可堆叠、移动单条（沿用旧 Banner 行为） |
| tooltip | `primary` 底 + `primaryForeground` 12，4 / 8，圆角 4；桌面悬停、触屏长按；也需键盘可达 |
| 设置弹窗（macOS ≥840） | 960×640，圆角 8，`shadow-lg`；左列 176 分组导航（5 个类目标题下 12 组，两入口共用同一份清单；`muted` 底 + 右描边；选中项 `card` 底 + `shadow-sm`），右栏内容；底部关闭文字按钮；不显示「设置」大标题，右栏不重复分组名 |
| 设置全页（Android / 窄屏） | 窄屏单列；宽屏时每个类目内左右两列（中缝 32），隐私分组通栏；「已保存」用中性 toast |

### 4.7 进度、加载、骨架

| 场景 | 规格 |
|---|---|
| 确定进度 | 高 8（细档 4），`muted` 轨道，`primary` 填充；数字在条外、等宽、12 |
| 不确定进度 | 32% 宽度扫光 1.3s；只在没有总量的场景（生成、清理） |
| 最近删除倒计时 | 高 4，`destructiveInk` 填充，`muted` 轨道 |
| 骨架 | `muted` 块，12 高、圆角 4，1.6s 呼吸；列表行 = 28 圆 + 两行；首载优先骨架，不遮罩全页 |
| 行内加载 | 14px 细环（2px 环，一段透明），按钮内 / 环境检查行；`semanticLabel` 必填 |
| 周打点 | 7 个 10px 圆：有日总结 = `primary` 实心，无 = 1px `input` 空心；标签 11 |
| 首启步骤 | 30 圆：已完成 = `secondary` + check；当前 = 2px `primary` 环 + 等宽数字；未来 = 1px `input`；连接线 1px `border` |

### 4.8 空态与引导

以下空态与引导的布局是本轮规范；文案与出口以现有 l10n 与现有交互为准（§10），示例文字只示意层级，不作为新增文案或新出口的依据。

- 空态：48 圆 `muted` 底 + 20px `mutedForeground` 图标；标题 15 · 600；说明 13 `mutedForeground`，最宽 34ch；**一个**出口（`secondary` 或 `outline` 小按钮）。
- 今天无录音：「今天还没有录音 / 开始监听后，声音会自动整理成文字，存在这台电脑上 / 检查麦克风」。
- 搜索无结果：「没有找到「关键词」/ 换一个更短的关键词，或把包含最近删除打开再试 / 清除搜索」。
- 未配置模型：中性引导卡（`card` + `border`，16 内边距，图标 + 标题 14 · 600 + 说明 13 + `outline`「去配置」），不是错误横幅、不用红。

### 4.9 导航：侧栏与 dock

| 形态 | 规格 |
|---|---|
| 桌面侧栏（≥840） | 宽 220（展开）/ `max(48, windowControls.width)`（收缩，macOS 实际 **70**，AUDIT D4/D5）；`card` 底 + 右 1px `border`；品牌区高 56（18px 墨块标记 + 衬线 15 · 600 产品名）；**4 个 destination**（今天 / 归置 / 总结 / 搜索）：图标 16 + 标签 13.5，行高 36、圆角 6；**设置按钮固定在左下角**（同一行样式，`margin-top:auto` 推到侧栏底部，不占 destination 计数）；选中 = `accent` 底 + `foreground` · 500；计数角标 18 高 `primary` 反色（**中性，不用红**）；macOS 红绿灯占位 70×28；固定表面，不玻璃、不投影 |
| 底部 dock（<840） | 5 项（今天 / 归置 / 总结 / 搜索 / 设置），项宽 62、项高 52、容器高 64（6 内边距）；`popover` 底 + `border` + `shadow-lg` + 圆角 16；选中项 `accent` 底 + 圆角 12；图标 20 + 标签 10.5；宽 `min(400, 100% - 32)`；底部 12 + 安全区；正文底部留白 = dock 高 + 16 |
| 页面切换 | 5 个 Tab：今天 / 归置 / 总结 / 搜索 / 设置；`currentTabIndexProvider` 不变；无 URL 路由 |
| 页面到达 | 子页用 200ms 淡入 + 8px 上移（替代 Prism 卡片转场）；弹窗内跳子页先 pop 再 push |

### 4.10 HUD 小窗（唯一玻璃）

- 窗口机制一律不动：一次创建 + show/hide 复用、startDrag → performDrag、透明窗、置顶、全屏可见、整窗可拖、点按本体不恢复主窗；停止监听时整窗隐藏（HUD 不显示「已停止」）。
- 视觉：原生 `NSVisualEffectView` 垫层（`.hudWindow`、`darkAqua`、圆角 16）+ Flutter 内容层 `background` 74% + `inkBorder` 1px + **圆角 16（与原生玻璃层一致，避免四角露出玻璃条）**；**永远暗色**（独立 `ShadApp`，`ThemeMode.dark`）。
- 状态覆盖「监听中 / 录音中 / 已暂停」；停止时窗口隐藏。暂停时字幕区优先显示暂停原因。
- 结构：状态行（7px 点 + 状态文字 13 · 600 + 录音中才显示的 21px 等宽计时 + 最右 13px pin 开关，28 命中区；每次开始监听自动回到置顶）→ 26px 电平波形 → 滚动实时字幕（贴底跟随，上滚暂停、回底恢复；partial `foreground` + 光标，定稿 `inkMuted`，12 / 1.5；空流显示占位）→ 底部「结束本段」（仅录音中，左，`inkForeground` 12）+「打开主窗口」（右，`inkMuted` 12）。
- 尺寸 270×270（`macos/Runner/MainFlutterWindow.swift` 与 AUDIT D2）；**文字大小固定 1.0（D3）**：不接应用级偏好，也不随系统 textScaler 放大；验收按此口径，BACKLOG 记一条「HUD 若要缩放需先解决固定窗与多行滚动字幕的溢出」。
- 不放「停止监听」。

### 4.11 保留自绘（换 token，不换行为）

| 自绘件 | 规范 |
|---|---|
| 日历面板 | 选中 = `primary` 实心 + `primaryForeground`；今天 = 1px `ring` 环；确认日 = `secondary` 底；有录音的日子数字下 3px `foreground` 点；未来日期 `opacity .4` 禁用；月/年标题 **Noto Serif SC 15 / 22 · 600（D2）**；星期缩写 11 `mutedForeground`；数字等宽 |
| 实时波形 | 48 柱，柱宽 3、gap 3；录制中 = `foreground`，监听中 = `primary`，静默柱 25% 不透明；无人声保持 4% 低基线 |
| 说话人时间轴 | 条带 14 高，命中区 40；五级灰（55% 不透明）铺在 `muted` 轨道；已播层 = `foreground` 22%；播放头 2px `foreground` + 12px 圆形把手（`card` 底 + 1px `border`）；拖动预览松手才 seek；tooltip「拖动定位」；无图例 |
| 隐私流向图 | 三节点横排（3:4:3，箭头列 104）或纵向堆叠；节点 = `card` + `border` + 圆角 8；本机节点用 `primary` 实心小角标强调「不出第三方」；不用颜色区分节点 |
| gpt_markdown | 衬线 16 / 29，限宽 680；标题衬线；链接 `foreground` 下划线；代码块 `muted` 底；引用左边 2px `border`；表格 1px `border`；checkbox 用 `primary`；alert tip/note/important/warning 全中性，只有 caution 用 `destructiveInk` |

---

## 5. 版式骨架

### 5.1 断点与宽度

| 常量 | 值 | 含义 |
|---|---|---|
| 宽屏断点 | **840** | `< 840` 用 dock（窄屏）；`≥ 840` 用侧栏（宽屏） |
| 侧栏展开 / 收缩 | **220 / max(48, 红绿灯宽)**（macOS 70） | 250ms 过渡；侧栏固定、不玻璃；展开态 4 个 destination + 左下设置按钮 |
| 页面内容宽 | 今天 **720** / 搜索 **720** / 总结正文 **680** / 片段详情 **760** / 上限 **1120** | 单列限宽居中；阅读行宽不膨胀 |
| 页 gutter | **24**（宽屏）/ **16**（窄屏） | `PageFrame` + `PagePadding` 统一 |
| 桌面默认窗口 | 1536 × 1050 | 与原生侧 `defaultContentSize` 一致 |
| 设置弹窗 | 960 × 640（左列 176；右栏内边距 24） | 小屏按可用空间收缩，水平 48 / 垂直 40 inset |
| HUD | 270 × 270 | 固定，不可缩放；文字大小固定 1.0 |

### 5.2 每页骨架与主操作

| 页面 | 必需状态 | 每屏唯一主操作 |
|---|---|---|
| 今天 | 正常 / 空 / 首载骨架 / 已停止 / 录音中 / 监听 / 暂停 / 失败横幅 / 历史日期 | 「总结今天」（反色，页头右端；历史日期 = 看/补生成） |
| 归置 | 待确认列表 / 最近删除列表 / 空 / 展开卡 / 二次确认 | 无页面级主操作；每张展开卡「是正事，参与总结」是卡内主操作 |
| 总结 | 未配置引导 / 空 / 待生成 / 生成中 / 完成 / 失败 / 周视图 | 「生成今日回响」/「生成本周回响」 |
| 搜索 | 空 / 建议词 / 结果 / 加载更多 / 无结果 / 包含最近删除 | 搜索框是主入口，无按钮 |
| 设置 | 全页（Android/窄屏）/ 双栏弹窗（macOS ≥840） | 无（即时保存） |
| 片段详情 | 加载 / 正常 / 播放中 / 失败 | 播放；操作排最多三项 |
| 模型页 | 检查中 / 推荐档 / 下载中 / 已装 / 失败 | 下载 / 开始使用 |
| 首启 | 三步（隐私 / 授权 / 模型） | 下一步 / 开始使用 |
| HUD | 监听中 / 录音中 / 暂停（停止时窗口隐藏） | 「结束本段」（仅录音中） |

### 5.3 页面头部

- 桌面（≥840）：页面不放大标题；今天页页头 = 衬线日期 24 + 前后箭头（32 图标，命中 44）+ 状态胶囊 + 右端「总结今天」。其它页靠侧栏选中项表明位置。
- 窄屏（<840）：页头 = 衬线 `pageTitle` 24 · 32，与页面内容左对齐；今天页保留日期作为标题。
- 总结页：日视图日期切换居中；周视图标题「本周回响 · 12月1日—12月7日」衬线 22。
- 空态 / 错误不替换页头，保持位置稳定。

---

## 6. 反例清单（走查硬项）

1. **任何蓝色**：按钮、链接、焦点环、文本选中、进度填充、图标。`shadcn_ui` zinc 默认的 `selection` 是蓝色（亮 `#B4D7FF` / 暗 `#355172`），必须覆写为 §2.2 的中性灰。
2. **青瓷、青灰、琥珀、绿、橙**：旧状态色全部退役；库默认 success 绿 / warning 橙也不许出现。
3. **红色用于非删除 / 非错误**：不标记录制、不做选中、不做强调、不做计数角标（D4）。
4. **只靠颜色区分状态**：每个状态必须同时有形状与文字（WCAG 1.4.1）。
5. **渐变、彩色阴影、玻璃**：固定表面不玻璃、不投影；唯一玻璃与模糊在 HUD 原生层。
6. **Material 组件与 Material 默认色**：gpt_markdown 必须显式接线，不能落回紫/蓝回落主题。
7. **悬浮按钮（FAB）**：主操作固定在页头、卡内或稳定底栏。
8. **裸色值**：页面不出现 `Color(0x…)` 或随手 hex；只走 `EchoTokens` / 组件主题。
9. **比例字宽的数字**：所有会变的数字必须 mono + tabular。
10. **低对比文字承载关键信息**：次要文字压 muted 底也 ≥4.5；禁用态不承载唯一信息。
11. **随手新造灰阶**：只用 §2.2 的阶梯；中间灰不够用时改语义，不新加第十二种灰。
12. **用阴影叠层级**：层级靠空间、背景与描边；阴影只给浮层（菜单、toast、对话框、dock）。
13. **扫描线 / 彩色数据可视化 / 装饰性图标墙 / 大圆角卡片堆叠**：不属于这个产品。

---

## 7. 与旧 Prism 对照表

| 旧（Prism） | 新（shadcn 中性） | 处理 |
|---|---|---|
| 蓝 primary `#3B82F6`（seed / 交互 / 录制） | 反色 `primary`（亮 `#18181B` / 暗 `#FAFAFA`） | 交互靠反色与层级，不靠色相 |
| 录制蓝 · 波形 · 计时 | `ink` 墨块 + `inkForeground` 实心点 | 形状承担状态，计时仍等宽 |
| 青瓷 `#8FBBA9` / `jadeDeep`（监听 / 确认） | 空心环 / `secondary` 实心徽章 + 勾 | 色相退场，形状分层 |
| 青灰 `#97A1B2` / `slateInk`（处理中） | `outline` 徽章 + 三根条纹 | 动态本身说明「在跑」 |
| `dangerInk #945151` / `danger #B58585` | `destructiveInk`（`#B91C1C` / `#FCA5A5`）+ `destructive`（`#DC2626` / `#F87171`） | 唯一保留的彩色语义 |
| 暖纸 `#F1EEE8` / 夜墨 `#0D1015` | `#FFFFFF` / `#09090B` | 去掉暖调，纯 zinc |
| `SurfaceLevel` page → card → block → inset | `background` / `card + border` / `muted` / `ink` | 四级仍在，取值换 token |
| 说话人五色 `speakerPalette` | 五级中性灰 + 文字标签 | 身份不再靠色相 |
| 玻璃三档（关 / 标准 / 超清） | 设置项删除；仅 HUD 原生 `NSVisualEffectView` | D1；旧 `glass` 键忽略、下次写入丢弃 |
| `NavigationSidebar` / `NavigationDock` | 应用侧自组（shadcn_ui 无导航件） | 侧栏 220 / max(48, 70)、4 项 + 左下设置；dock 5 项、计数角标 |
| `BannerHost` + `BannerLevel` | Sonner（顶部、自动消失） | 成功中性、失败危险 |
| `AppTextStyle` 13 档 | `EchoTextStyle` 13 档（Geist + CJK 回退） | pageTitle / 品牌 / 日期 / 总结正文 / 日历月标题衬线 |
| Prism `Glyphs` + Lucide 双轨 | Lucide 单轨（shadcn_ui 内置 lucide_icons_flutter） | 图标一律 currentColor |
| `CardPageRoute` 卡片转场 | 200ms 淡入 + 8px 上移（弹窗内先 pop 再 push） | 无卡片缩放 |

---

## 8. 冲突点与回写清单（本轮以 UI.md 为准）

1. **DESIGN.md §2.1–2.4（蓝 / 青瓷 / 青灰 / 说话人五色）全部作废**。理由：2026-12-03 用户拍板「蓝色全部移除，唯一彩色 destructive，青瓷/青灰退役，说话人 5 级中性灰」。DESIGN.md 需在交付轮整体重写。
2. **DESIGN.md §5 与 docs/PRODUCT.md「外观设置」的玻璃档位三档（关/标准/超清）作废**。D1：设置 → 外观只留「文字大小」；HUD 原生玻璃保留且不是设置项。`docs/PRODUCT.md` 第 41 行需回写；`ui_prefs.json` 的 `glass` 键读取忽略、下次写入丢弃。
3. **DESIGN.md §2.6 / RESEARCH「应用图标去蓝」**：现有图标是蓝声纹 `#3B82F6`，与无蓝界面冲突。改为墨块 `#18181B` + 白色声纹（五根条），需重跑 `tool/gen_icons.py`；本文件只定方向，图标不在本页展示。
4. **AGENTS.md 基调「Prism 液态玻璃」作废**，由本轮用户决策取代；交付时同步更新 AGENTS.md 与 DESIGN.md，避免下一轮误读。
5. **`shadcn_ui` 默认 `selection` 蓝色**：库默认值与无蓝红线冲突，主题层显式覆写（§2.1）。
6. **AGENTS.md「Material 已清零」与新增 `material_ui` 底座**：页面仍不 import Material 控件；仅 `ThemeMode` 等类型例外；`gpt_markdown 1.4.1` 基于 `material_ui`，必须显式主题接线。
7. **PRODUCT.md「说话人」未提颜色**，无需回写；DESIGN.md 的 `speakerPalette` 改五级灰。
8. **HUD 文字大小固定（D3）**：与「应用级文字大小即时生效」的全局预期不一致，属固定 270×270 窗的刻意例外；验收按 HUD 固定 1.0 执行，BACKLOG 记「HUD 缩放需先解决溢出」。
9. **D2 与旧「页面标题一律衬线」不冲突**：搜索片段标题本来就不是页面标题，本轮明确为无衬线；日历月标题属文档标题，保留衬线。

---

## 9. 自检记录（展示稿）

**工具**：本机 Google Chrome（headless=new）+ DevTools 协议；脚本 `selfcheck.mjs`（截图 + 运行时检查）；截图目录 `walkthrough/design-system/`。

**检查结果**：

| 项 | 结果 |
|---|---|
| 页面可打开 | 通过；14 个 section（00–13）全部渲染 |
| 亮暗切换 | 通过；`data-theme` 由按钮切换，`body` 背景 `#FFFFFF` ↔ `#09090B` |
| 横向溢出 | 1440 / 900 / 390 三个宽度均 `scrollWidth == viewport`，无越界元素 |
| 蓝色残留 | 计算样式（color / background / border / outline）0 处蓝；样式表 hex 0 处蓝 |
| 截图 | 当前 `selfcheck.mjs` 产出 5 张整页：`light-1440.png`、`dark-1440.png`（整页 0.5×）、`light-900.png`、`light-390.png`、`dark-390.png`；`walkthrough/design-system/` 里另有 28 张早期分 section / 设置弹窗截图（旧版脚本产物，本脚本不重拍，不作为本轮证据） |
| 目视检查 | 已看：首屏、颜色、字体、状态矩阵、按钮、表单、徽章、卡片、弹层、版式；文字可读、层级正确、无裁切 |
| 表格窄屏 | 390 下对比度表与迁移表自动换行，不撑破页面 |

**未验证项**：

- 真实 Flutter 渲染（本页是 HTML 规范稿，不代表 `shadcn_ui` 的字重/行高逐像素一致）。
- macOS / Android 真机、HUD 原生毛玻璃与透明窗（需实机）。
- 系统缺少 PingFang SC / Songti SC 时的回退观感（Android 的 Noto Sans CJK 未在本机预览）。
- `textScale 2.0` 与应用级「文字大小」叠加（主窗；HUD 按 D3 固定 1.0；HTML 稿无 Flutter textScaler，实施后按旧口径跑）。
- 对比度为脚本计算值，未用系统辅助功能工具复核。

---

## 10. 备注与交接

- **应用图标重绘**：已按本文件落地——墨块 `#1C1B18` + 纸白声纹 `#F1EEE8`，`gen_icons.py` 已产出 macOS / Android 全套。
- **桌面窗口红绿灯占位**：沿用原生逻辑，只换侧栏顶部留白为 70×28；不动 `macos/Runner`。
- **动效时长**：呼吸 1.8s、条纹错峰 0.15s、不确定进度 1.3s、主题切换跟系统；「减少动态效果」下全部停用（呼吸点静止、骨架静止、stripe 静止），HUD 呼吸点不启动属预期。
- **文案**：沿用现有 l10n；不新增技术词；「玻璃」相关设置文案随 D1 删除。

---

## 11. 落地修订（2026-12-03）

实现走查后，以下条目按最终代码回写；其余条目按本文件执行，落地细节以代码为准。

- **今天页保留可展开 ClipCard 流**：不改为 §4.5 的紧凑时间线行。LiveClip 置顶，已存片段用 `ClipCard`（`clip_card.dart`）依次排，卡片可展开文字稿与说话人进度带；排序只作用于已存片段。
- **录音状态卡按最终实现**：状态行 = 8px 点 + 标题 + 右置 24 等宽计时；底部动作行左侧 = 40 视觉方形主开关（+2 padding 抬到 44 命中）+ 一行提示，录音中右侧 = 「结束本段」文字按钮；整卡 `ink` 底 + 圆角 8 + 内边距 20。原 §4.5 的「点 10 / 无左侧开关」不再适用。
- **其余与实现一致**：颜色 / 字体 / 按钮 / 输入 / 开关 / 滑块 / 分段 / 徽章 / 弹窗 / Banner / 进度 / 空态 / 导航 / HUD / Markdown / 图标均按本文件落地；日历面板的选中 / 今天 / 录音点 / 未来禁用同样按本文件实现。
- **滑块未覆写库默认**：实装用 `ShadSlider` 默认轨道 8 / 拇指半径 10（直径 20），与 §4.3 写的 4 / 16 有差异；以实装为准，DESIGN.md §5.3 已按代码回写。

---

*本文件由 UI 设计师（loop-ui）产出，2026-12-03。展示稿与本文不一致时，以本文为准；实现与本文不一致时按缺陷处理。*
