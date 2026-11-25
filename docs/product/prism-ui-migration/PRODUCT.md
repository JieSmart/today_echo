# PRODUCT — Prism UI 全量迁移轮

> 本轮是「迁移轮」：产品功能语义一律以现有 `docs/PRODUCT.md` 为准，本文只定义**界面体系怎么从 Material 换到 Prism**。本文不发明任何新功能；迁移过程中冒出的新想法一律进 `BACKLOG.md`。

## 终点

用户最终得到：打开今日回响，看到的不再是 Material 体系界面，而是 Prism 组件（chen08209/prism_ui）构成的液态玻璃风格界面；从今天页到归置、总结、搜索、设置、子页、弹窗、HUD 小窗，**每一条迁移前能走通的路径，迁移后原样能走通**，Material 依赖清零。

## 目标用户

作者本人（非技术型中文用户），macOS 桌面为主、Android 随身为辅。迁移对他意味着「界面换了气质，但每个按钮还在老地方、每件事还按老做法办」——最怕的是：东西挪走了找不到、字大了排版破掉、录音总结这条主线中途坏掉。

## 迁移主线（一行动词链）

升基线 → 引依赖 → 换根 → 建样张 → 迁今天 → 迁归置 → 迁总结 → 迁搜索 → 迁设置 → 换弹窗 → 迁子页 → 迁HUD → 清零 → 追文档

（对应 RESEARCH.md 第 9 步路线；「根节点一次性切换 + 按 Tab 分块渐进」，大爆炸与双主题并行已被否决。）

**回归底线（贯穿全程）**：每完成一块并合并，既有产品主线「录音 → 处理 → 总结 → 留存 → 搜索」必须仍可走通——手动冒烟至少覆盖：监听触发录音、片段落库归置、点击生成总结、搜索命中、设置改动生效；`dart analyze` 零新增告警、受影响包测试全绿。任何一块合并后底线破了，先修再前进。

## 每一环

| 环节 | 用户看到/做什么 | 默认方案（零配置） | 可选项（高级） | 失败时怎么办 | 验收标准（可观察） |
|---|---|---|---|---|---|
| 1. 升基线 | 无感知（工程步骤） | Flutter 3.47.9 → 3.50.0（vfox 管理），全仓 analyze + 各包测试 | 无 | 3.50 有 API 破坏则单独提交先修，不与迁移混在一起 | analyze 零新增告警、九包测试全绿、macOS 启动冒烟正常，**界面与升级前无任何差异** |
| 2. 引依赖 | 无感知 | pubspec 以 git 引入 prism_ui，锁 `ref: 6c47901`（与 FlClash 指针、本地技能文档基线一致） | 迁移稳定后单独提交评估升 v0.1.3（7831ade3）；不跟 main | 编译不过则回退该提交，基线仍干净 | app 正常编译运行，**界面无变化**（尚未接线）；`pub get` 成功 |
| 3. 换根（里程碑一） | 打开 App：壳已是 Prism——桌面 840px+ 是 Prism 侧栏、Android/窄屏是 Prism 浮动玻璃 dock（拍板 1）；五个 Tab 内容暂仍是旧 Material 页（混排期已知观感代价，按块消失） | `MaterialApp.router` → `PrismApp`：注册三委托（AppLocalizations + 新写 AppUiLocalizations + GlobalWidgetsLocalizations，**过渡期保留 GlobalMaterialLocalizations** 让未迁移页不断言）；壳层 adaptive_scaffold → Prism 双形态：桌面 `NavigationSidebar`、Android/窄屏 `NavigationDock` 浮动玻璃 dock（固定 `NavigationBar` 仅作 dock 异常时回退，拍板 1）；443 行 EchoTheme 重写为 Prism ThemeData（琥珀做 seed、青瓷映射 success/warning 语义色）；**go_router 此步一次性退役**，换 Prism 原生导航（CardPageRoute 栈 + 状态切页），壳层导航状态语义照旧（5 Tab indexedStack 等价物） | 玻璃档位参数在根上预留三档（默认即拍板 2 的双端 standard） | 任一 Tab 打不开或主链路断，回退本步提交 | ① 5 个 Tab 全部可点击切换、内容照常显示；② 录音→总结→搜索手动冒烟通过；③ 明暗主题切换生效且有 Prism 淡入淡出；④ textScaler 2.0 下壳层（侧栏/dock）不溢出；⑤ 全仓已无 go_router 引用 |
| 4. 建样张 | 打开「Prism 验收样张页」：一页看全全部形态——列表行、左右分置行、表单输入、开关滑条、分段控制、自组下拉、徽章、弹窗、Banner 轻提示、加载指示、日历面板、波形、玻璃开/关对比、明暗两套 | 样张页随根切换后第一时间建好；**仅调试入口**（debug 侧栏项或快捷键），不进用户导航；此后每块走查都拿它对照 | 无 | 形态在样张页就溢出/破相的，先在样张页解决再进页面迁移 | ① 打开样张页能看到上述全部形态；② textScaler 2.0、明暗、玻璃三档逐项过一遍无溢出无破相；③ 后续每块验收记录里能引用样张对照 |
| 5. 迁今天 | 今天页整体换 Prism：时间线行式列表 → ListRow/DecorationListItem 系；录音状态卡、连续天数读数重贴 Prism token；自绘波形/日历面板保留、只换 token；日期切换行（前后箭头 + 居中日期）换 Prism IconButton 形态 | 组件映射按 RESEARCH 缺口清单执行 | 无 | 该页功能坏则回退本块提交，页面退回 Material 版继续可用 | ① 今天页全部界面为 Prism 组件（无 Material 痕迹）；② 监听→触发录音→实时字幕→HUD 呼出照常；③ 日历面板星期/月名显示正常；④ textScaler 2.0 不溢出、明暗正常；⑤ 840 断点双栏正常 |
| 6. 迁归置 | 归置页换 Prism：待确认/最近删除两列表、到期倒计时、恢复/彻底删除按钮全部 Prism 形态；页内「待确认/最近删除」下划线 Tab 行 → SegmentedControl（标签带计数） | 行式列表 + Chip 系（MetaChip/TonalChip）替换自绘徽章；确认弹窗暂留 Material（弹窗步统一换） | 无 | 同上 | ① 归置页为 Prism；② 三分类流转（疑似确认、反悔、恢复、彻底删除二次确认）照常走通；③ 最新在前排序不变；④ textScaler 2.0 不溢出 |
| 7. 迁总结 | 总结页换 Prism：参与片段确认、日总结/周总结按钮、Markdown 总结正文展示 | gpt_markdown **保留外库**，但必须显式样式表配色接线（Prism 树下无 Material Theme，不接线会落紫色 M3 回落主题——本块必验） | 无 | Markdown 配色异常按「显式接线未生效」处理，不许带紫上线 | ① 总结页为 Prism；② 点击生成→流式出字→落盘→通知照常；③ 总结 Markdown 正文配色与 Prism 主题一致（明暗各验一次，无紫色回落）；④ 历史补生成、周总结照常 |
| 8. 迁搜索 | 搜索页换 Prism：SearchField、命中高亮、按天分组、加载更多 | 短词回退、分页逻辑不动，只换皮 | 无 | 同上 | ① 搜索页为 Prism；② 搜索命中句高亮、按天分组、翻页照常；③ 「包含最近删除」开关生效；④ textScaler 2.0 不溢出 |
| 9. 迁设置 | 设置页换 Prism：全部分组行、开关、滑条、供应商域表单 | DropdownButtonFormField（1 处）→ PopupMenu 锚定自组（4 个选项：open_id/user_id/chat_id/email）；桌面双栏设置弹窗本步先原样保留 Material 弹窗（弹窗步统一换），页内行先换 | 无 | 同上 | ① 设置页为 Prism；② 供应商增删改、测试连接、拉取模型列表、总结/判定指派照常；③ 模型档位、各项开关改动即时生效；④ Android 窄屏全屏 tab 页与 macOS 弹窗两形态都在 |
| 10. 换弹窗 | 所有弹层与轻提示换 Prism：设置双栏弹窗、日历弹窗、确认弹窗 → AlertDialog/showFormSheet；SnackBar×14 → 顶部 Banner；加载指示 → ActivityIndicator 系 | showDialog×15、SnackBar×14、CircularProgressIndicator×20 按映射表逐个替换 | 宽屏大弹窗可用 showFormSheet 居中表单卡 | 动画收尾闪烁（FlClash #3077/#3080 同类）出现时：先记录，该弹层可局部关玻璃兜底 | ① 全部弹窗为 Prism 形态；② **逐个弹窗盯动画最后一帧无闪烁、无外框消失**；③ 轻提示从顶部 Banner 出现、多条可堆叠；④ textScaler 2.0 下每个弹窗不溢出 |
| 11. 迁子页 | 片段详情页、本机语音模型页换 Prism | 模型页下载清单 SplitRow → ListRow 插槽；EchoStepper 保留自绘、换 Prism token | 无 | 同上 | ① 两子页为 Prism；② 列表进子页是 Prism 卡片转场；③ 模型下载清单逐文件状态实时更新、断点续传不受影响；④ textScaler 2.0 不溢出 |
| 12. 迁HUD | 录制中 HUD 小窗照常浮出，内部控件为 Prism，**不用玻璃** | hud_sub_app 的 MaterialApp → PrismApp（子 engine 独立装配全套 delegates）；透明窗口机制、一次创建 + show/hide 复用、拖动手势链路**一律不动，只换 UI 树** | 无 | 子窗渲染异常则回退本块，HUD 退回旧树 | ① 录制中 HUD 照常浮出、实时字幕与计时正常；② 整窗可拖、tap 不误触；③ show/hide 复用不重建、无句柄泄漏；④ 透明窗口无黑底 |
| 13. 清零（里程碑二） | 无感知，但这是终点的硬门槛 | 删全部 material.dart imports（31 文件）、GlobalMaterialLocalizations、MaterialLocalizations 4 处用点（日历字符串进自有 ARB）、go_router 残留 | 无 | 清零后编译/测试红，逐项恢复排查，不许留「暂时注释」 | ① `grep` 验证：apps/today_echo 与 UI 相关代码 material import 归零、MaterialLocalizations 引用归零、go_router 引用归零；② 全部页面/弹窗/子页/HUD 走查一遍全通过；③ 九包测试全绿 |
| 14. 追文档 | 无直接感知（文档轮） | DESIGN.md 重写为 Prism 液态玻璃规范；PRODUCT.md 界面描述追平；AGENTS.md 基调段更新 | 无 | — | 文档与代码逐条一致（按 checklists 第六节一致性核对），无「文档说 A 代码是 B」 |

## 零配置兜底

| 项 | 默认方案 | 说明 |
|---|---|---|
| 液态玻璃档位 | **macOS 与 Android 均默认标准档（standard）**（2026-11-23 用户拍板） | 设置里三档：关 / 标准 / 超清；ultra 永不做默认。玻璃关时全 App 呈 Prism 无玻璃形态，功能零损失。库内自动降级兜底：设备不支持 shader 滤镜时「只磨砂不折射」，无需用户操作。Android 真机走查必须专项验玻璃开启下的稳定性（Adreno Vulkan 前科，M2 必验项） |
| UiLocalizations 20 条内置文案 | 新写 `AppUiLocalizations implements UiLocalizations`，20 条（back/cancel/clearSearch/close/copy/cut/dialog/hidePassword/more/noSearchResults/paste/reset/select/search/selectAll/showLess/showMore/showPassword/sort/submit，锁定 ref 源码核实）映射到自有 ARB，**中英两份齐备** | App 启动即注册委托，用户零配置；不注册则包内控件直接断言崩溃 |
| 日历字符串 | 星期缩写、月年格式进自有 ARB（中英两份）或 intl DateFormat | MaterialLocalizations 4 处用点清零，日历显示不回退英文硬编码 |
| prism_ui shader 资产 | 随包自带（liquid_glass.frag 等），无下载、无配置 | git 引入一次后进 pub 缓存，构建不依赖外网 |
| 混排期过渡 | GlobalMaterialLocalizations 保留至清零步（**已完成**：环 13 清零，app.dart 与 hud_sub_app.dart 委托清单已不含 Material 本地化委托，Material 主题桥已删） | 未迁移的 Material 页面在 PrismApp 下正常渲染，不崩溃；观感混排是已知代价，按块消失 |
| 既有功能零配置项 | 全部不动 | 大模型零配置兜底、模型档位自动推荐、三源下载等既有兜底机制原样保留，迁移只换皮不换逻辑 |

## 决策记录（AI 定，不待拍板）

| 决定 | 理由 | 谁定的 |
|---|---|---|
| 依赖锁 `6c47901`，不跟 main | 0.1.x API 未定、每日提交；FlClash 3.5 周才挪一次指针，锁定策略被验证 | AI（RESEARCH 结论 + 用户已拍板 git 引入） |
| 保留自绘：日历、波形、说话人时间轴、步进器 | prism_ui 无对应物，且四者本就自绘，只换 token 成本最低 | AI（RESEARCH 缺口清单） |
| 保留外库：gpt_markdown、lucide 图标 | 无对应物；lucide 55 个内容图标与 Prism Glyphs（20 个静态符号）分两轨 | AI（RESEARCH 缺口清单） |
| 下拉 → PopupMenu 锚定自组；徽章 → glyph 叠自绘小标 + Chip 系 | 库内无 Dropdown/Badge，FlClash 同款做法 | AI（RESEARCH 缺口清单） |
| 样张页只走调试入口，不进用户导航 | 它是验收工具不是产品功能 | AI |
| 断点沿用现状口径（840 双栏） | 迁移不重排信息架构，断点语义不变；ViewScope 阈值由应用自定 | AI |
| HUD 用子 engine 内独立 PrismApp；透明窗口/拖动/复用机制不动 | 机制层已踩平的坑不重踩，只换 UI 树 | AI |
| 混排期按「壳 Prism + 页 Material」推进，不做双主题并行 | FlClash 先例 + 同名类冲突会让适配层膨胀 | AI（用户已否决双主题） |
| 迁移全程在 worktree 分支小步提交，每块一个可 revert 的提交 | 项目习惯：main 只收验收过的合并 | AI（项目 AGENTS.md） |
| SegmentedControl 替换归置页 Tab 行（总结页日/周切换本就是行式分段、直接换皮） | 归置页 _TabButton 是页内自绘下划线 Tab，SegmentedControl 形态等价且统一 | AI（代码核实 sort_page.dart _TabButton / summary_page.dart _ViewToggle） |
| SplitRow 全部退役（5 文件 24 处引用） | ListRow 的 title/trailing 插槽天然左右分置，从根上替代 | AI（RESEARCH 结论） |

## 异常处理表

状态列：2026-11-24 按已实现代码与测试如实更新（阶段 6 第 1 轮一致性核对，依据见 `CONSISTENCY.md`）。「已实现」= 代码落地且有测试/走查证据；「待走查」= 依赖真机人眼确认；「未验证」= 无证据。

### 通用异常 E1–E11

| 编号 | 场景 | 产品行为（迁移后口径） | 状态 |
|---|---|---|---|
| E1 | 第一次打开，什么都没有 | 迁移不改首启语义：3 步引导（隐私说明→授权→下模型）在新界面下走通，引导完成即监听。验收：新 UI 下首次启动引导全程可走完 | 已实现（onboarding 全 Prism，app_shell_test/onboarding_test 覆盖；引导全程手点走查待做） |
| E2 | 拒绝关键权限（之后又想开） | 权限流程不动；拒绝提示与「去设置」直达按钮换成 Prism 形态，行为不变 | 已实现（onboarding 权限步骤 Prism 化，行为不变） |
| E3 | 断网 / 网络慢 | 模型下载三源自动选、断点续传逻辑不动；失败提示从 SnackBar 换 Banner 呈现，文案不变 | 已实现（Banner error 呈现，下载逻辑未动） |
| E4 | 处理中退出 / 被杀 | 启动补跑、Android 对账逻辑不动；补跑不阻塞界面出现——新 UI 下首屏照常先出 | 已实现（装配与补跑逻辑未动） |
| E5 | 长时间无数据 | 空状态引导（今天页无录音、搜索无结果）换 Prism 形态，引导语义与文案不变 | 已实现（今天页 emptyDay、搜索 NullStatus+Illustration） |
| E6 | 数据非常多 | 列表换 SliverPrismList 等懒加载方案；搜索分页（每页 50 条）不动。验收：长列表滚动不卡、翻页正常 | 已实现（搜索分页 50 不动；生产列表仍 ListView，量级内等价——PrismListView 仅样张页用，见 CONSISTENCY P3） |
| E7 | 存储不足 / 电量低 | 磁盘阈值暂停监听逻辑不动；暂停原因提示换 Prism 形态 | 已实现（暂停横幅 _WarnBanner 分原因给出口） |
| E8 | 外部服务失败（接口报错、密钥失效） | 失败文案净化（sanitizeSummaryError）不动；错误页/通知呈现换 Prism 形态 | 已实现（净化共用函数未动，错误呈现 scheme.error 小字） |
| E9 | 误操作 | 彻底删除二次确认、恢复、防重入提示全部保留，确认弹窗换 Prism | 已实现（showFloatingDialog+AlertDialog，危险按钮 style 传 dangerInk） |
| E10 | 第二天再打开 / 重启 | 监听恢复、开机自启逻辑不动；新 UI 下行为一致 | 已实现（逻辑未动） |
| E11 | 换设备 / 重装 | 数据目录与迁移检查逻辑不动，与本轮无关 | 不适用（迁移不触碰数据层） |

### 迁移特有异常

| 编号 | 场景 | 产品行为 | 状态 |
|---|---|---|---|
| M1 | 设备不支持玻璃 shader（isShaderFilterSupported=false 或 shader 加载失败） | 库内自动降级「只磨砂不折射」，无报错无感知；走查确认降级观感可接受。shader 加载失败进程内永久跳过属库行为，接受 | 已实现（库行为，无代码）；降级观感走查待做 |
| M2 | Android Adreno Vulkan 崩溃（FlClash #2961 同类） | 双端默认标准档（拍板 2），异常时引导用户到设置改回关玻璃；真机走查 Android 时专门验玻璃开启下的稳定性 | 未验证（Android 真机走查未做，必验项） |
| M3 | HUD 子窗玻璃采不到桌面壁纸（LiquidGlassHost 只捕获 Flutter 场景内内容） | HUD 不用玻璃，维持自绘描边块形态 | 已实现（hud_sub_app 不传 liquidGlass） |
| M4 | 迁移中途回退 / 某块迁移后主链路断 | 每块一个小步提交、可独立 revert；混排期壳已 Prism、未迁移页仍 Material 可正常渲染。回退后界面退回该块迁移前形态，功能不受损 | 部分（混排期已过；「每块可 revert 提交」未落实——环 3–14 代码 79 文件全部堆在 worktree 工作区未提交，见 CONSISTENCY 流程观察） |
| M5 | gpt_markdown 在 Prism 树下落 Material 回落主题（紫色 M3 观感） | 用其样式表机制显式配色接线；验收明暗两套下无紫色回落 | 已实现（GptMarkdownTheme 显式接线含 checkbox/table/alert，summary_page_test 明暗各验） |
| M6 | 下拉选择、徽章无现成组件 | 下拉用 PopupMenu 锚定自组；导航计数用 glyph 叠自绘小角标、语义徽章用 Chip 系。样张页收录形态供对照。注：Android 底栏用浮动 NavigationDock（拍板 1），玻璃 dock 误触列入 Android 专项观察项 | 已实现（PopupAnchor/PopupMenu、_SidebarBadges/_DockBadges、TonalChip/MetaChip、StatusBadge/TriageBadge 重写）；dock 误触待 Android 走查 |
| M7 | 玻璃/弹层动画收尾瞬间闪烁或外框消失（FlClash #3077/#3080 同类） | 弹窗步逐个弹窗盯最后一帧；出现时记录并该弹层局部关玻璃兜底；用户侧可通过玻璃档位调低自救 | 待走查（动画末帧需人眼，WALKTHROUGH 留用户） |
| M8 | textScaler 2.0 下第三方组件溢出/挤压（shadcn #257、forui 长尾同类） | 每块验收必跑 textScaler 2.0；溢出先自查布局，库内缺陷记 issue 并本地绕过（限高/换组件），不许带溢出合并 | 已实现（helpers 固定 textScaler 口径 2.0→1.6 钳制，各块 text_scale 测试） |
| M9 | prism_ui 0.1.x API 变动 / 上游破坏性更新 | 锁定 6c47901 不自动升级；任何升级单独提交、单独验收 | 长期有效（锁 ref 未动，pubspec/lock 一致） |
| M10 | go_router 退役后路由/深链行为变化 | 根切换步一次性定案换 Prism 原生导航；本机应用无 URL/深链需求，无外部入口依赖路由。验收：全部页面到达路径走查通过 | 已实现（router.dart 删、CardPageRoute 栈、router_test 改写导航测试；路径走查 WALKTHROUGH 通过） |
| M11 | 日历字符串清零时遗漏（MaterialLocalizations 死角） | 清零步 grep MaterialLocalizations 归零为硬门槛；日历页走查中英两套各验一次 | 已实现（intl DateFormat+initializeDateFormatting，grep 归零，calendar_test 中英用例） |
| M12 | 明暗切换在 Prism 下丢主题（旧 EchoTheme 消费点残留） | 页面取色统一走新 Prism 主题通道；每块验收明暗各跑一遍 | 已实现（无 ThemeExtension 通道；明暗各验测试 app_test/summary_page_test；视觉走查留用户） |

## 不做什么（这一版）

- **不重排信息架构**：页面结构、导航层级、五个分区语义、设置分组结构全部保持现状，只换视觉与组件。
- **不动七包业务逻辑**：core/audio/speech/data/summary/platform/acceptance 的代码不改（acceptance 若因界面断言需适配，单独小提交处理）。
- **不新增产品功能**：任何新想法（含 Prism 顺手带来的能力，如 emoji 字体、remoteFocus 等）进 BACKLOG，本轮不接。
- **不改 l10n 既有 key**：只新增（UiLocalizations 映射、日历字符串），不改不删。
- **不动 HUD 透明窗口机制本身**：一次创建 + show/hide 复用、拖动手势链、透明窗口配置原样，只换 UI 树。
- **玻璃不做 ultra 默认**：ultra 仅作为设置里的可选档。
- **不做双主题并行**：不保留「Material 主题 + Prism 主题」运行时切换；旧主题代码（灯下誊写 + 月浸靛青变体）彻底删除（2026-11-23 拍板）。
- **不做 iOS/Windows/Linux**：平台范围不变。
- **不做性能重构**：除列表懒加载等迁移必需外，不借机重构。
- **新增设置项仅一处**：「文字大小」（PrismApp textScale，2026-11-23 拍板）；除此之外不新增任何设置或功能。

## 待用户拍板（最多 4 个）

| # | 问题 | 选项 | 推荐 | 理由 | 用户决定 |
|---|---|---|---|---|---|
| 1 | Android 底栏形态 | A. 固定 NavigationBar（贴近现状）/ B. 浮动 NavigationDock 玻璃 dock / C. 桌面用侧栏、Android 固定、dock 不用 | A | 浮动 dock 的玻璃透镜跟随手指有误触前科（FlClash #2509）；唯一用户用惯固定底栏；且 docked 形态下玻璃折射本就有限（RESEARCH 实现备注），选 A 观感损失最小 | **2026-11-23：B（浮动 NavigationDock）**——用户主动选玻璃质感，接受误触风险；走查时把「dock 误触」列为 Android 专项观察项，异常时提示用户回退固定栏 |
| 2 | 玻璃默认档位确认 | A. macOS 默认标准、Android 默认关（社区验证稳妥）/ B. 双端都默认标准 / C. 双端都默认关 | A | Android 有 Adreno Vulkan 崩溃未证实修复（#2961），默认关是退路；macOS Impeller 默认启用、Apple Silicon 无压力，默认开标准档让「液态玻璃风格」在主力机上成立 | **2026-11-23：B（双端都默认标准）**——用户拍板；Android 真机走查必须专项验玻璃开启下的稳定性（M2 升级为必验项），异常时建议用户改回关 |
| 3 | 旧「灯下誊写 / 月浸靛青」主题去留 | A. 彻底删除旧主题代码，只留 Prism 新主题 / B. 月浸靛青转译为 Prism 配色变体保留（灯下誊写删除）/ C. 旧主题整套保留为可切换回落 | A（若想留月色可选 B） | 旧主题是 Material ThemeData，保留即与「Material 清零」冲突、要长期维护两套；琥珀 seed 色值会迁入 Prism 主题，视觉记忆不丢。C 与已拍板方向直接矛盾，不建议 | **2026-11-23：A（全删，不留月色）**——旧主题代码彻底删除，AppThemeVariant 变体机制一并移除，只留 Prism 新主题一套 |
| 4 | Prism 应用级 textScale 是否接现有设置 | A. 接：设置页新增「文字大小」行，接 PrismApp textScale 参数 / B. 不接：维持跟随系统 textScaler，PrismApp 不传 textScale | B | 现有验收口径就是跟随系统的 textScaler 2.0；接应用级缩放属新增设置项（本轮不新增功能），且双轨缩放（应用级 × 系统级）叠加行为要额外验收。将来想要再进 BACKLOG | **2026-11-23：A（接）**——用户拍板新增「文字大小」设置行接 PrismApp textScale；这是本轮唯一新增设置项，验收须覆盖：设置改动即时生效、与系统 textScaler 叠加不溢出（textScaler 2.0 × 应用档位最坏组合跑一遍）、持久化重启后保持 |

### 2026-11-24 追加拍板（主题主色换蓝）

**2026-11-24 主题主色换蓝 0xFF3B82F6，琥珀全退役**——主色 = 标准蓝 `0xFF3B82F6`（seed/recording 同值）；「录制与主动」语义（录制点/波形/计时/主按钮）一并换蓝，不再保留琥珀；recordingDeep `0xFF2F6BD8`（按下/呼吸档）、recordingInk `0xFF1D4ED8`（亮底文本，对暖纸 5.8:1 ≥4.5:1）、recordingOn `0xFFFFFFFF`（蓝底文字，AA-large）。界面最终色板 = 蓝（主色）+ 青瓷（监听/确认）+ 青灰（处理中）+ dangerInk（危险），青瓷/青灰/危险色值不动。代码、DESIGN.md §2、UI.md §2.2/§3、AGENTS.md 基调段同批追平。

## 实现备注（技术）

- 关键文件落点：`apps/today_echo/lib/ui/app.dart`（根节点）、`lib/ui/theme/theme.dart`（443 行主题 → Prism ThemeData）、`lib/ui/adaptive/adaptive_scaffold.dart`（壳）、`lib/ui/router.dart`（go_router，退役）、`lib/ui/hud/hud_sub_app.dart`（HUD 根）、`lib/ui/pages/today/calendar_panel.dart`（MaterialLocalizations 4 处用点）、`lib/ui/pages/settings/settings_sections.dart`（DropdownButtonFormField 1 处）。
- PrismApp 参数快照（RESEARCH 已核实 lib/app.dart）：无 routerConfig；textScale/min/max、liquidGlass、stackedBanners、bannerTopInset、localizationsDelegates 等全套按 FlClash `lib/application.dart` 接法。
- 混排期转场不一致（Material 页 ↔ Prism 页切换转场不同）是已知观感代价，按块消失，不作为缺陷记录。
- 清零 grep 口径：`apps/today_echo` 内 `package:flutter/material.dart` import（31 文件）、`MaterialLocalizations`、go_router 三项归零（go_router 现存引用集中在 app 主窗与测试，9 个 lib 文件 + 测试文件，退役随根切换步）；packages 七包非 UI 层若有个别 material 引用（如 acceptance 驱动），在 TECH.md 阶段定口径，不在本文件预设。
- 组件用法参照 FlClash 源码（`lib/application.dart`、`lib/manager/theme_manager.dart`、`lib/common/app_localizations.dart`、`lib/pages/home.dart`）。

## 一致性核对记录（2026-11-23，product-loop 一致性模式）

核对范围：PRODUCT.md（迁移主线 14 环、拍板 4 项）、UI.md（液态玻璃规范）、prototype/showcase/showcase-spec.md（样张页规格）、RESEARCH.md（组件映射事实）；代码事实以 `apps/today_echo` 现状与 `.agents/skills/prism-ui/references/`（锁定 ref 6c47901）为基准。

### 逐条结论

| 核对项 | 结论 |
|---|---|
| 拍板 1（Android 浮动 NavigationDock） | PRODUCT 拍板表已记 B；**UI.md §4.1 已体现**（浮动 dock + 固定栏回退），无需改；PRODUCT 环 3 原写「Android/窄屏是 Prism 底栏」与拍板矛盾 → 已改为「浮动玻璃 dock（拍板 1）」；RESEARCH 实现备注「若选固定底栏」的条件句已改为已拍板口径 |
| 拍板 2（玻璃双端默认 standard） | PRODUCT 零配置表/拍板表一致；**UI.md §2.1 已体现**（双端默认 standard）；PRODUCT 环 3 可选项列原写「本步可先默认关」与拍板矛盾 → 已改「默认即双端 standard」；M2 异常原写「Android 默认关玻璃」与拍板矛盾 → 已改「异常时引导改回关」 |
| 拍板 3（旧主题全删不留月色） | PRODUCT 不做什么/拍板表、UI.md 开头与 §2.3（AppThemeVariant 整体删除）、§3.2（moon 族不迁）一致；UI.md「moon 全族 12 色」与代码不符（theme.dart 实有 17 个 moon 常量）→ 已改 17 |
| 拍板 4（设置新增「文字大小」接 PrismApp textScale） | PRODUCT 拍板表/不做什么一致；UI.md §2.1 textScale 行、§6 叠加验收一致；showcase §9 第 4 步最坏组合一致，均无需改 |
| UiLocalizations 键数 | PRODUCT/RESEARCH/UI 均写「21 条」，锁定 ref 6c47901 源码（lib/l10n.dart）实为 **20 条 getter**（含 dialog，无 sort 之外的差异；技能参考 foundation/ui-localizations.md 同为 20 条）→ 三份文档统一改为 20 条并附键清单 |
| 下拉选项数 | PRODUCT 环 9、UI.md §4.4、RESEARCH 缺口表、showcase §3.8 原写「5 个选项」，代码实为 **4 个**（open_id/user_id/chat_id/email）→ 四处统一改 4 |
| SplitRow 退役 | PRODUCT 决策记录、UI.md §4.2（ListRow title/trailing 插槽）、RESEARCH 缺口表一致；代码核实 5 文件 24 处引用，决策记录已补注 |
| 徽章 → Chip 系 | UI.md §4.8 与 RESEARCH 缺口表一致；RESEARCH 原「9 处 Material Badge（导航计数角标）」口径失真（真 Material Badge 仅 adaptive_scaffold 1 处，其余为自绘徽章）→ 已改；UI.md §4.8 同步注明 |
| Glyphs 数量 | UI.md「约 20 个」→ 技能参考 glyphs.md 实列 20 个静态符号 → 改为「20 个静态符号」 |
| 色值 | 琥珀 seed 0xFFE2A75C、青瓷 0xFF8FBBA9、青灰 0xFF97A1B2：UI.md §2.2 与旧 theme.dart（EchoColors.seed/jade/slate）逐一相符；recordingDeep/Ink/On、jadeDeep、slateInk、danger/dangerInk、paper/night、speakerPalette 五色亦全部相符；onSuccess 0xFF0E1F19 为 UI.md 新定值（旧 theme 无此 token，属新配对色，合理） |
| 验收口径 | textScaler 2.0（PRODUCT 各环 + UI.md §6 + showcase §9）、明暗各跑一遍（PRODUCT 环 3/7 + UI.md §6 + showcase §9 第 1-2 步）、玻璃三档（PRODUCT 零配置表 + UI.md §5.1 + showcase §8/§9 第 5 步）、清零 grep 三项归零（PRODUCT 环 13 + 实现备注）四处表述一致；无矛盾 |
| 异常表 M1-M12 | M1 降级链与 UI.md §5.3 一致；M7 处置顺序（记录 → 局部关玻璃 → 不带闪烁合并）与 UI.md §5.3 逐字一致；M2 已随拍板 2 修平；M6 已补 dock 观察项；其余与 UI.md 玻璃边界（HUD 不玻璃 M3、弹层盯最后一帧）一致 |
| 组件名/参数抽查 | UI.md 与 showcase 引用的 Prism 组件名（NavigationSidebar/NavigationDock/ScaffoldBar/DecorationListItem/ListRow/generateSection/Card/NullStatus/SegmentedControl/PopupAnchor/PopupMenu/PopupMenuItem/PopupMenuSection/PopupValueText/BannerHost/BannerLevel/ActivityIndicator/LoadingBar/SkeletonText/SkeletonPill/LiquidGlassScope/LiquidGlassStyle.regular 等）全部能在技能参考索引命中；参数抽查相符：Switch 轨道 52×32、SegmentedControl 高 44、ListRow trailing 保半行、Checkbox 三态、LoadingBar 240ms/200ms、NullStatus 高度 <560 小插画、Banner 同文案同级别自动合并、Card fillsSelection/isError、AppCorner 九常量、AppTextStyle 13 级、ThemeData 桌面默认 compact+shrinkWrap |
| 主线环 ↔ showcase 区块 | 环 4 列的全部形态在 showcase §1-8 均有对应区块；showcase 每区块可回溯到环 4 或 M6/M7/M11 走查要求，无无出处区块 |
| grep 计数复核 | RESEARCH 实现备注的计数与 2026-11-23 实测基本相符； Snackbar×14 为子串口径（showSnackBar 调用 3 处 + 测试 2 处，多为 theme/方法名）、Chip 口径已注明全仓 20/lib/ui 15、Tooltip×8（`Tooltip(` 6）、MaterialLocalizations 4 用点在 calendar_panel 单文件（narrowWeekdays/firstDayOfWeekIndex/formatMonthYear/currentDateLabel）→ 已在 RESEARCH 备注中标注口径 |

### 本轮修平的差异（改了什么、为什么）

1. **UiLocalizations 21→20 条**（PRODUCT 零配置表、RESEARCH 三处、UI.md §2.1）：以锁定 ref 源码为准；键清单四份文档现完全一致（back…submit 共 20）。
2. **下拉 5→4 选项**（PRODUCT 环 9、UI.md §4.4、RESEARCH 缺口表、showcase §3.8）：以 settings_sections.dart 实际 items 为准。
3. **环 3 壳层与玻璃默认口径**（PRODUCT）：「Android/窄屏是 Prism 底栏」「本步可先默认关」为拍板落地前的旧稿残留，与拍板 1/2 矛盾，改为浮动 dock 与双端 standard；M2「Android 默认关玻璃」同步修平。
4. **RESEARCH 实现备注玻璃条**：条件句「若选固定底栏」改为已拍板口径，避免 loop-dev 误读为待定项。
5. **Badge 计数口径**（RESEARCH 缺口表与实现备注、UI.md §4.8）：「9 处 Material Badge」实为 1 处真 Material Badge + 8 处自绘徽章引用，注明归属防止清零步误 grep。
6. **moon 族 12→17 色**（UI.md §3.2）：以 theme.dart 常量数为准。
7. **Glyphs「约 20 个」→「20 个静态符号」**（UI.md §4.10）：以技能参考图标目录为准。
8. **showcase §8 注**：补「LiquidGlassScope.quality 不传时库默认 ultra，8.1/8.2 显式传 standard/ultra」，防止实现者漏传参数导致对照区档位与设置三档口径错位。
9. **PRODUCT 决策记录**：补 SegmentedControl 归属（归置页 _TabButton、总结页 _ViewToggle 代码核实）与 SplitRow 退役规模（5 文件 24 处），环 5 的「SegmentedControl 可替换页内 Tab 行」从今天页移到环 6 归置页（今天页无页内 Tab，代码核实）。
10. **RESEARCH grep 计数备注**：补口径说明（子串 vs 调用点、生成物排除），数字本身未发现需要改的硬错误。

### 未改动但值得走查时留意的点

- PRODUCT 环 4「明暗两套」与 showcase §9「样张页不并排渲染明暗、同一页面两遍」不矛盾（前者是形态清单要覆盖明暗，后者是实现口径），已确认无歧义。
- 环 12 HUD「不用玻璃」与 UI.md §5.2、M3 一致。
- 环 14 追文档在本文档体系之外（改的是 docs/ 三文档），与本轮四份产物无交叉冲突。

## 2026-11-24 变更注记（用户手点反馈，第 2 轮）

> 以下为迁移交付后的用户反馈变更；正文各环记录保留为当时状态，以此节为准。

- **样张页整体下线**：环 4「建样张」产物（`ui/showcase/` 9 区块 + `showcase_test.dart` + `prototype/showcase/showcase-spec.md`）已全部删除，调试侧栏/dock 入口移除；「样张页只走调试入口」的零配置条目随之作废。
- **HUD 改用 Prism 液态玻璃**：环 12「不用玻璃」与 M3「维持自绘描边块」的状态作废；HUD 固定 `LiquidGlassQuality.standard`（不跟设置档位），玻璃 pane 替代 card 底 + 描边。M3 的限制仍成立半边——透明窗采不到壁纸，玻璃无真模糊，壁纸经半透明 tint 透出。
- **HUD 玻璃 pane 去背景 → 原生真玻璃（2026-11-25 用户拍板，取代上面两条 pane 方案）**：「矩形背景」真根因是 PrismApp home 路由（CardPageRoute）的 `settledFillOf => surface` 铺满整窗不透明 Prism 表面色（2026-11-25 像素实证 RGB(17,19,26)），与玻璃/原生配方无关；修复 = HUD 子 app `home: null` + `onGenerateRoute` 返回 `prism.HomeRoute`（settledFill 透明）。玻璃质感升级为原生 `NSVisualEffectView`（hudWindow 材质）垫在 Flutter view 底下——系统合成器实时采样桌面模糊（Electron vibrancy 同款），Dart 只画内容 + 夜墨纱 0.70（2026-11-25 定档）+ 1px 描边；LiquidGlass 自采样方案在该窗彻底退役。
- **HUD 置顶可切换（新功能）**：右上角 pin 图标，默认置顶（保持原行为），点击经 `today_echo/hud_window` 原生通道切 `NSWindow.level`（floating ↔ normal）；窗口创建/复用/透明/拖动机制不变。
- **桌面侧栏设置入口挪左下角**：桌面导航收为 4 项（今天/归置/总结/搜索），设置改为侧栏左下角常驻入口直开弹窗；Android/窄屏 dock 保持 5 项（设置 Tab）。
- 一致性记录中「环 12 HUD 不用玻璃与 UI.md §5.2、M3 一致」「主线环 ↔ showcase 区块」等条目均以上述变更后状态为准。
