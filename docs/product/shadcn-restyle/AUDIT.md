# 今日回响 · 现有产品闭环体检（shadcn 迁移轮）

- 体检日期：2026-12-03
- 代码基线：`/Users/jiesmart/CodeProjects/today_echo/.worktrees/wt_shadcn`，HEAD `d7c7e71`（UI 代码与 main 一致；main 工作区未提交的日志改动未纳入）
- 路径约定：下文 `ui/`、`services/`、`bootstrap/`、`test/` 均相对 `apps/today_echo/`；`macos/` 相对 `apps/today_echo/`
- 文档基线：项目根 `docs/PRODUCT.md`、`docs/DESIGN.md`、`docs/CONTRIBUTING.md`、`AGENTS.md`、`docs/今日回响 产品设计原型/`
- 方法：只读代码与文档；按 product-loop `references/checklists.md` 第二、三、四、六节逐环核对；每条带 `文件:行号`
- 本次未运行 App、未跑测试、未做真机走查；凡涉及真机视觉的结论（HUD 毛玻璃、透明四角、玻璃观感、文字放大溢出）均以代码与既有测试为据，待阶段 5 真机验证
- 范围：从第一次打开到「晚上点一下拿到总结」，再到「一个月后一句话搜到」；同时核对本轮 UI 迁移会碰到的状态语义、导航与 HUD 契约

> 结论先说：**现状主线是通的，没有 P0。** 本轮迁移不是补功能，而是把一套已经跑通的行为换一层皮。最大风险不在「页面画得像不像 shadcn」，而在三件事：**状态语义在去蓝后是否还分得清、HUD 的原生透明窗与毛玻璃是否被新壳破坏、840 断点与 4/5 导航契约是否在重写侧栏时丢失。**

---

## 一、一句话结论与最该先处理的三件事

**主线骨架完整，普通人按引导可以走通；现有闭环缺口集中在首启强依赖（权限、模型下载）和失败态的诚实呈现，均非本轮迁移引入。**

最该先处理的三件事：

1. **先定「无蓝状态语义矩阵」，再动任何页面。** 当前「录制/监听/处理中/待确认/已确认/最近删除」分别依赖蓝、青瓷、青灰、红；去掉蓝和青瓷后，如果只把颜色换成灰，用户会分不清机器是否在听、哪段需要自己动手。
2. **HUD 只换内容，不碰窗口机制与原生玻璃层。** 现有生产代码已经有原生 `NSVisualEffectView` 真玻璃（`macos/Runner/MainFlutterWindow.swift:124-142`），但 DESIGN/CONTRIBUTING/AGENTS 仍写着「HUD 不用玻璃」——这是本轮最危险的文档陷阱。
3. **导航侧栏/dock 按应用侧重建，但保留 840 断点、桌面 4 项 + 左下设置、窄屏 5 项的既有契约。** 现有测试已经把这些行为钉死（`test/adaptive_test.dart:17-283`），重写时不能顺手改成「5 项侧栏」。

现状闭环缺口里，最靠近终点的是：**总结页在片段流读取失败时会伪装成「今天没有录到对话」**（`summary_page.dart:179-187`、`:471-479`），以及**总结生成只有三步定时动画、没有实际进度或预计时间**（`summary_page.dart:119-128`、`:761-789`；真实生成在 PRODUCT 证据里是 238–470 秒）。这两条会直接影响「晚上点一下拿到总结」的体验，但不是本轮换皮必须修的，建议进 BACKLOG 或在阶段 4 顺手处理。

---

## 二、从代码反推的主线

### 2.1 一行动词链

`打开 → 读引导状态 → 看隐私说明 → 授权麦克风/通知 → 环境检查并下载本机模型 → 完成引导即开始监听 → 人声触发录音与实时字幕（macOS 另有 HUD）→ 静音超时或手动结束收尾 → 自动降噪/转写/说话人分离/任务意义判定 → 三分类归置（待确认/最近删除/直接参与总结）→ 用户确认待确认 → 点击生成日总结或周总结 → 落盘/可选飞书/通知 → 回看、跨天搜索、到期清理与恢复`

### 2.2 逐环落点

| # | 环节 | 用户看到/做什么 | 代码落点 | 备注 |
|---|---|---|---|---|
| 1 | 打开 | 设置加载中显示加载页；加载失败显示错误页；未完成引导进引导页 | `ui/app.dart:50-77`；`ui/app.dart:160-181` | 引导状态来自 `settings.onboardingDone` |
| 2 | 首启隐私说明 | 三步指示第 1 步：产品名 + 隐私流向图 + 最近删除说明 + 「我知道了，继续」 | `ui/pages/onboarding/onboarding_page.dart:64-75`、`:293-343`；`ui/widgets/privacy_flow.dart:47-221` | 隐私流向图横/纵自适应 |
| 3 | 授权 | 第 2 步：麦克风必选、通知可跳过；麦克风未授权时「下一步」禁用 | `ui/pages/onboarding/onboarding_page.dart:347-455` | 拒绝后只有文案与再次请求，没有直达系统设置（见 A1） |
| 4 | 模型 | 第 3 步：环境检查（内存/空间/下载源）+ 四档模型 + 下载清单 + 进度；装完出现「开始使用」 | `ui/pages/onboarding/onboarding_page.dart:76-99`；`ui/models/model_setup_panel.dart`；`ui/models/model_setup_controller.dart:128-216` | 必须装完才能完成引导（见 A2） |
| 5 | 开始监听 | 完成引导写入 `onboardingDone` 后立即 `startListening()`；桌面托盘/HUD 随之出现 | `ui/pages/onboarding/onboarding_page.dart:41-56`；`bootstrap/app_bootstrap.dart:588-595`、`:653-708` | 上次主动停止则重启不恢复；暂停不算主动停止 |
| 6 | 监听/录音 | 「今天」页头状态胶囊 + 内联状态卡 + 时间线；录音中计时、波形、实时字幕 | `ui/pages/today/today_page.dart:96-176`；`ui/pages/today/recording_status_card.dart:57-250`；`ui/pages/today/today_page.dart:633-880` | 历史日期隐藏实时元素 |
| 7 | HUD | macOS 监听时浮出 270×270 独立小窗；状态点/标题/计时、波形、滚动字幕、结束本段/打开主窗口/置顶 | `ui/hud/live_hud.dart:208-489`；`ui/hud/hud_sub_app.dart:40-105`；`ui/hud/hud_window_keeper.dart:75-187`；`macos/Runner/MainFlutterWindow.swift:95-182` | 仅 macOS；一次创建 + show/hide |
| 8 | 收尾 | 连续 3 分钟无人声自动结束，或手动「结束本段」；裁尾静音、落库、回监听 | `ui/pages/today/recording_status_card.dart:189-205`；`ui/hud/live_hud.dart:449-466` | 手动结束不打断监听 |
| 9 | 后处理 | 降噪 → 整段转写 → 说话人分离 → 判定；片段状态从「处理中」到「待确认/已确认/最近删除」 | `bootstrap/app_bootstrap.dart:392-549`；`services/triage_service.dart:85-160`；`ui/widgets/triage_badge.dart:29-62` | 失败自动重试；判定失败最多 3 次后手动重试 |
| 10 | 归置 | 「归置」页两个 tab：待确认（展开就地播放 + 是正事/不是正事）、最近删除（倒计时 + 恢复/彻底删除） | `ui/pages/sort/sort_page.dart:40-101`、`:137-349`、`:384-530` | 最近删除彻底删除要二次确认 |
| 11 | 总结 | 总结页日/周切换；未配模型显示引导；点「生成」后三步动画 → Markdown；可重新生成/飞书链接 | `ui/pages/summary/summary_page.dart:111-258`、`:396-442`、`:444-500`、`:616-790`、`:901-1015` | 只在用户点击时生成；历史日期可补生成 |
| 12 | 搜索 | 300ms 防抖全文检索，按天分组，命中高亮；「包含最近删除」默认关；分页 | `ui/pages/search/search_page.dart:36-173`、`:232-302`、`:369-418`、`:452-640` | FTS5/LIKE 在仓储层，UI 只消费 |
| 13 | 长期留存 | 最近删除到期清理；保留策略清音频留文字；连续记录天数；当晚无录音提醒 | `bootstrap/app_bootstrap.dart:551-565`；`services/triage_service.dart:380-427`；`ui/pages/today/today_page.dart:336-372` | 清理节奏启动一次 + 每 24 小时 |

PRODUCT.md 对应：录音链路 `:19`、处理链路 `:21`、总结链路 `:22`、留存链路 `:23`、界面分区与 HUD `:25`、外观设置 `:41`、首启引导 `:48`。代码与 PRODUCT 的主线一致；差异集中在 HUD 视觉实现与部分失败态呈现（见 §五）。

---

## 三、闭环断点清单（现状）

严重度：P0 走不到终点；P1 能走到但多数人会卡或出错；P2 体验差；P3 细节。**本轮体检未发现 P0。**

| 编号 | 严重度 | 环节 | 断点 | 普通人会遇到什么 | 依据 | 建议 |
|---|---|---|---|---|---|---|
| A1 | P1 | 首启授权 | 麦克风被拒后只给文案与「授权麦克风」重试，没有「打开系统设置」直达按钮；`RealPermissionGateway` 只返回 bool | 拒一次后系统不再弹窗，用户被留在禁用的「下一步」前，得自己找到 macOS 系统设置 → 隐私与安全性 → 麦克风 | `ui/pages/onboarding/onboarding_page.dart:370-394`、`:439-445`；`platform/permissions/real_permission_gateway.dart:15-46` | 建议进 BACKLOG；若本轮顺手做，只加一个「打开系统设置」出口按钮（macOS `x-apple.systempreferences:...Privacy_Microphone`，Android 应用设置页），不改授权流程 |
| A2 | P1 | 首启模型 | 引导第三步必须等模型装完才出现「开始使用」；断网或三源全挂时无法进入主界面，只能重试 | 首次打开且网络差/无网时，用户停在第 3 步，看不到主界面；虽有三源（GitHub、hf-mirror、ModelScope）与断点续传，但没有跳过或内置小模型 | `ui/pages/onboarding/onboarding_page.dart:76-99`；`ui/models/model_setup_controller.dart:137-149`；`ui/models/model_setup_panel.dart:740-773` | 属于产品约束（无 VAD 模型无法监听），不建议硬做跳过；至少把「需要联网、约多大」提前说清，并保留失败原因与重试。进 BACKLOG 延续上轮 A1-4 |
| A3 | P2 | 归置 | 待确认/最近删除两条流读取失败时走 `orElse: SizedBox.shrink()`，空白且无错误/重试 | 数据库或流异常时，归置页像「没有数据」，用户会以为片段丢了 | `ui/pages/sort/sort_page.dart:113-120`、`:361-368` | 补错误态：一句人话 + 重试；不要用空态冒充 |
| A4 | P2 | 总结（终点） | 当天片段流读取失败被 `orElse: const []` 吞掉，`clipCount == 0` 时显示「今天没有录到对话」 | 读取失败被误报为「今天没录到」，用户不会去重试，直接拿不到总结 | `ui/pages/summary/summary_page.dart:179-187`、`:471-479` | 区分「空」与「读失败」；失败给重试 |
| A5 | P2 | 今天/搜索/总结 | 页面加载失败直接显示 `$error` 原始异常（今日时间线、搜索、总结加载） | 用户看到英文异常/数据库错误，违反「不出现技术词」；现有 `today_page_test.dart:699-705` 还断言了原始错误文本 | `ui/pages/today/today_page.dart:113-118`；`ui/pages/search/search_page.dart:281-288`；`ui/pages/summary/summary_page.dart:233-240` | 统一走 `sanitizeSummaryError` 同款人话净化 + 重试；本轮不改则进 BACKLOG |
| A6 | P2 | 归置待办 | 待确认只有导航角标计数，没有提醒、期限或到期默认处理 | 用户忙几天后待确认越积越多，只有一个小数字，容易一直不处理；总结会一直少这些片段 | `ui/adaptive/adaptive_scaffold.dart:142-148`、`:452-470`；`ui/providers/providers.dart:265-271` | 保持「不打扰」原则的前提下，可在角标之外给一次温和提醒（与 21:30 提醒同通道），或明确接受「只靠角标」 |
| A7 | P2 | 文字大小 | 应用级「文字大小」只传给主窗 `PrismApp.textScale`；HUD 独立 engine 未接收该偏好 | 用户把文字调到 1.5 倍，主界面变大，HUD 仍按系统大小；小窗可读性不一致 | `ui/app.dart:46-47`、`:106-109`；`ui/hud/hud_sub_app.dart:69-76`（无 textScale） | 要么经窗口通道把 textScale 推给 HUD 并包 MediaQuery，要么在设置文案/验收里明确「HUD 固定字号」；二选一，别沉默 |
| A8 | P2 | 状态语义 | 同一个「监听中」在三个表面用三种表达：页头胶囊青瓷、HUD 青瓷、录音状态卡灰点 | 颜色语言不统一；本轮去蓝后如果只做 token 替换，会继续分叉 | `ui/pages/today/today_page.dart:387-399`；`ui/hud/live_hud.dart:229-233`；`ui/pages/today/recording_status_card.dart:109-119` | 迁移前先统一状态矩阵（见 §六.1），三处共用同一组件或同一映射 |
| A9 | P3 | 已确认片段 | 「反悔」动作的按钮文案复用了 `recoverClip`（「恢复」），与最近删除的「恢复」同字 | 用户可能以为是把片段从删除里恢复，语义不清楚 | `ui/pages/today/clip_card.dart:461-467`；`ui/pages/sort/sort_page.dart:501-506`；`l10n/app_localizations_zh.dart` 的 `recoverClip` | 改文案为「改回待确认」或「反悔」；迁移时顺手改 |
| A10 | P3 | 搜索分页 | `hasMore = hits.length == 50`；结果刚好 50 条时仍显示「加载更多」，点后才知道没有更多 | 多一次无意义点击，但不影响找到结果 | `ui/pages/search/search_page.dart:252`、`:324-353` | 可接受；如要改，用「本页满 50 且下一页探测」或文案「可能还有更多」 |
| A11 | P3 | 大量数据 | 今日时间线与归置列表用 `ListView(children: [...])` 一次构建全部卡片 | 一天几百段时首帧构建开销大，滚动可能卡 | `ui/pages/today/today_page.dart:182`；`ui/pages/sort/sort_page.dart:125`、`:373` | 改 `ListView.builder` 或分页；非本轮换皮必须 |
| A12 | P2 | 换设备/重装 | 没有导出/导入；Android 卸载即丢应用私有数据，macOS 换机需手动拷贝 `~/.today_echo` | 换手机或重装后旧记录找不回；与「文字永久保留」的承诺有落差 | 未找到导出/导入相关代码（`services/storage_location_service.dart` 只负责 macOS 改存储位置） | 进 BACKLOG（上轮 A1-17 延续）；本轮不扩范围 |
| A13 | P2 | 总结（终点） | 生成中只有 1.5s/3.3s 两步定时动画 + 转圈，没有实际进度、已用时或预计时间；真实生成可达数分钟 | 用户不知道还在不在跑，容易重复点击或关窗；点击「重新生成」又会覆盖 | `ui/pages/summary/summary_page.dart:119-128`、`:697-790`；PRODUCT 证据：238.7s / 470.7s | 至少显示已用时；能拿流式 token 就显示字数增长；不能则文案说明「可能需要几分钟，勿关窗」 |

补充：上轮体检已修的项目（自动监听、Android 对账、点击才总结、最近删除天数、彻底删除确认、历史日期补生成、判定重试上限、磁盘恢复自动续听、跨午夜换日等）本轮复核仍在位，未回退。

### 3.1 状态覆盖核对

| 页面/区域 | 已有状态 | 缺口 |
|---|---|---|
| 首启引导 | 隐私 / 权限（未授权、已授权、拒绝错误）/ 模型（检查中、推荐、下载中、校验中、已完成、失败、暂停、切换档位） | A1 权限拒绝无直达系统设置；A2 无跳过 |
| 今天页 | 加载中 / 加载失败 / 空（没录音）/ 空（分类下无片段）/ 监听 / 录音中 / 暂停（磁盘/权限/模型/其他）/ 停止 / 历史日期隐藏实时元素 | A5 错误文案原始 |
| 归置页 | 加载中 / 空（待确认/最近删除）/ 列表 / 展开 | A3 流错误无错误态 |
| 总结页 | 加载中 / 加载失败 / 空（没录到）/ 空（都进最近删除）/ 待确认未确认 / 待生成 / 生成中 / 完成 / 生成失败 / 周视图空 / 周生成中 / 周失败 | A4 片段流错误被当空；A13 无实际进度；A5 加载错误原始 |
| 搜索页 | 初始建议 / 加载中 / 空结果 / 结果 / 加载更多 / 没有更多 / 翻页失败 | A5 首屏错误原始；A10 恰好 50 条多一次点击 |
| 设置页/弹窗 | 加载中 / 加载失败 / 正常 | 保存失败没有用户可见提示（`settings_page.dart:146-149`、`settings_dialog.dart:187-190` 只 await `repo.save`，异常走 zone）；属既有行为，迁移时不要把它藏得更深 |
| 模型页 | 环境检查中 / 就绪 / 下载中 / 校验中 / 已完成 / 失败 / 暂停 / 切换档位 / 实时字幕模型安装 | 无 |
| 片段详情 | 加载中 / 无文字稿 / 加载失败 / 播放中 / 定位播放 | 无 |
| HUD | 监听 / 录音（计时+呼吸）/ 暂停（原因）/ 停止 / 空字幕占位 / 字幕滚动 | A7 文字大小不生效；其余无 |

### 3.2 零配置兜底核对

| 需要配置的地方 | 默认方案 | 兜底 | 判定 |
|---|---|---|---|
| 语音模型 | 环境检查后推荐档，用户确认下载 | 三源自动选快、断点续传、sha256、失败重试；但无内置模型/跳过 | 可用，首启强依赖网络（A2） |
| 大模型（总结/判定） | 不强制配置；总结页顶部引导卡，直达设置「大模型接口」 | 没有 Key 时判定失败按「疑似」保留，不丢内容；总结不调用模型 | 可用 |
| 远程转写 | 默认关闭 | 关闭时完全本机；开启后失败自动回退本机；实时字幕来源独立默认本地 | 可用 |
| 通知权限 | 可跳过 | 不影响录音与落库；只影响提醒/通知 | 可用 |
| 存储位置 | macOS 默认 `~/.today_echo`；Android 应用私有目录 | 设置里可改（macOS），迁移前做路径/空间检查；失败继续用原位置 | 可用 |
| 飞书 | 默认关闭 | 不配置不影响本地总结 | 可用 |
| 检查更新 | 启动静默检查，失败不打扰 | 设置「关于」手动再查；匿名请求 | 可用 |

### 3.3 隐私边界核对

| 边界 | 代码/文档 | 现状 |
|---|---|---|
| 音频与转写本机 | 降噪/分离/正式转写默认本机；PRODUCT.md:31 | 成立；远程转写默认关（`AppSettings` 默认值），实时字幕来源默认本地 |
| 判定只发文字 | 每段录完自动发文字稿到用户指派模型；PRODUCT.md:44 | 成立；不传音频、不传路径 |
| 总结只发文字 | 文字稿 + 术语表；周总结发日总结 Markdown + 术语表；PRODUCT.md:22、:44 | 成立；无音频/路径 |
| 密钥存储 | `config/llm.json` 明文，依赖数据目录权限；PRODUCT.md:42 | 成立；不入库、不外发、不进日志 |
| 检查更新 | 只发版本号与平台到 GitHub；PRODUCT.md:47 | 成立；匿名请求 |
| 界面可见性 | 首启隐私说明、设置隐私流向图、总结隐私面板 | 成立；迁移时必须保留文案与「本机/远程」区分 |

---

## 四、E1–E11 异常路线适用情况

| 编号 | 场景 | 是否适用 | 现状与落点 | 缺口 |
|---|---|---|---|---|
| E1 | 第一次打开，什么都没有 | 适用 | 三步引导 `onboarding_page.dart:64-99`；空数据目录会先引导 | 见 A1/A2 |
| E2 | 拒绝关键权限，之后又想开 | 适用 | 引导页错误文案 + 重试 `onboarding_page.dart:370-394`；暂停横幅按原因给出口 `today_page.dart:434-488` | 没有直达系统设置按钮（A1） |
| E3 | 断网/网络慢/境外资源不可达 | 适用 | 模型三源自动选快、断点续传（PRODUCT「模型安装」）；总结失败经 `sanitizeSummaryError`；远程 ASR 失败回退本机 | 首启模型仍强依赖网络（A2）；LLM 无网时只能等用户恢复 |
| E4 | 下载/上传/处理中途退出或被系统杀掉 | 适用 | 模型下载断点续传；启动修复补录 WAV（`bootstrap/app_bootstrap.dart:566-580`）；HUD 子窗 show/hide 复用 | 总结生成中途退出无续跑；属产品现状 |
| E5 | 长时间没有数据 | 适用 | 今日空态 `today_page.dart:637-655`；连续记录 N=0 不显示 `today_page.dart:336-372`；总结空态区分「没录到/都进最近删除/待确认」`summary_page.dart:471-479` | 无「是不是没在监听」的诊断入口（状态卡已给按钮） |
| E6 | 数据非常多 | 适用 | 搜索分页 50/页、加载更多（`search_page.dart:36-39`、`:232-302`）；检索走 FTS5/LIKE | 今日/归置列表非懒加载（A11）；搜索恰好 50 条多一次点击（A10） |
| E7 | 存储空间不足、电量低 | 适用 | 磁盘看门狗暂停 + 通知 + 恢复自动续听（`bootstrap/app_bootstrap.dart:520-548`）；暂停横幅 `today_page.dart:448-457`；「仅充电时处理」默认 Android 开 | 电量低本身没有独立提示，靠「仅充电时处理」降低消耗 |
| E8 | 外部服务失败（接口报错、密钥失效、额度用完） | 适用 | 判定失败最多 3 次后暂停自动重试，卡片给「重试」`services/triage_service.dart:27-79`；总结失败净化 `services/summary_error_sanitizer.dart`；远程 ASR 失败回退本机 | 无 Key 时判定每段落待确认，靠总结页引导卡提示；不会丢内容 |
| E9 | 误操作：误删、误关、重复点击 | 适用 | 彻底删除二次确认 `sort_page.dart:399-426`；重新生成覆盖前确认 `summary_page.dart:965-989`；最近删除可恢复 `sort_page.dart:501-506`；HUD 不提供「停止监听」`live_hud.dart:436-441` | 已确认片段「反悔」文案与「恢复」同字（A9） |
| E10 | 第二天再打开 / 重启电脑或手机 | 适用 | 按上次意图恢复监听 `bootstrap/app_bootstrap.dart:588-595`；HUD 恢复监听竞态补 show `hud_window_keeper.dart:92-100`；跨午夜回今天 `today_page.dart:69-77` | 无 |
| E11 | 换设备或重装，旧数据还在吗 | 部分适用 | macOS 数据在 `~/.today_echo`，重装/升级不丢；Android 卸载即丢；无导出/导入 | A12；进 BACKLOG |

产品无账号、无付费、无多人协作，因此「忘记密码、多设备登录、支付失败、退款、权限不足、冲突编辑」不适用。

---

## 五、文档与代码不一致

以「代码 + 最新拍板」为准；以下条目只记录事实，不在本文件改文档。**其中 D1、D10 是本轮迁移的高危项：按旧文档做会把已经落地的原生玻璃拆掉。**

| # | 位置 | 文档说 | 实际是 | 以哪边为准 | 建议 |
|---|---|---|---|---|---|
| D1 | `docs/DESIGN.md:284`、`:375`、`:408`；`docs/CONTRIBUTING.md:260-263`；`AGENTS.md:39` | HUD「不用玻璃」「维持自绘描边块」「透明窗采不到壁纸，只有 tint 无真模糊」 | 2026-11-25 起生产代码在 Flutter view 下垫了原生 `NSVisualEffectView`（`behindWindow`、`.hudWindow`、`darkAqua`、圆角 16），Flutter 只叠夜墨 0.70 + 1px 描边：`macos/Runner/MainFlutterWindow.swift:124-142`、`ui/hud/live_hud.dart:290-295` | **PRODUCT.md:41 + 代码**（原生真玻璃是 2026-11-25 拍板） | 更新 DESIGN/CONTRIBUTING/AGENTS：HUD = 原生毛玻璃 + Flutter 内容层；本轮迁移不得删原生层 |
| D2 | `docs/DESIGN.md:284`；`docs/CONTRIBUTING.md:222`、`:263` | HUD 尺寸 300×250；另一处写 300×380 | 原生 `hudContentSize = 270×270`（用户 2026-11-25 拍板）：`macos/Runner/MainFlutterWindow.swift:26-28`、`:144` | 代码 | 统一写 270×270；迁移后仍需真机量一次内容溢出 |
| D3 | `docs/DESIGN.md:284`、`:287` | HUD 转写区「最近两行」、partial 行尾不加光标 | 代码是全量滚动 `ListView.builder` + partial 行 `BlinkingCaret`：`ui/hud/live_hud.dart:400-434`；PRODUCT.md:25 也写「滚动多行」 | PRODUCT + 代码 | 更新 DESIGN 的 HUD 结构描述 |
| D4 | `docs/DESIGN.md:126` | 侧栏下方 5 个 `SidebarDestination` | 桌面侧栏 4 个（今天/归置/总结/搜索），设置改为左下角常驻按钮；窄屏 dock 才是 5 个：`ui/adaptive/adaptive_scaffold.dart:188-193`、`:277-283`；测试 `test/adaptive_test.dart:168-189` | 代码 + 测试 | 更新 DESIGN，写明桌面 4 + 左下设置、窄屏 5 |
| D5 | `docs/DESIGN.md:126` | 侧栏收缩 48px 图标条 | 外层宽度动画取 `max(48, windowControls.width)`；macOS 上 `windowControls = 70`，实际收缩宽 70：`ui/adaptive/adaptive_scaffold.dart:56-57`、`:208-212`；`ui/adaptive/app_view_scope.dart:53`；测试 `test/adaptive_test.dart:79-114` | 代码 + 测试 | 文档改「收缩 max(48, 窗口控件宽)；macOS 实为 70」 |
| D6 | `docs/DESIGN.md:313`、`:316` | 设置分组 11 个 | 实际 12 个（录音/总结/术语表/大模型/远程转写/飞书/存储/本机语音模型/外观/语言/隐私/关于）：`ui/pages/settings/settings_sections.dart:41-54`、`ui/pages/settings/settings_dialog.dart:215-228` | 代码 | 文档改 12 个；迁移后若分组调整再同步 |
| D7 | `docs/DESIGN.md:94` | 衬线只保留页面大标题、总结 Markdown 正文、品牌区产品名 | 代码还用在：搜索结果的片段标题 `ui/pages/search/search_page.dart:520-525`；日历月标题 `ui/pages/today/calendar_panel.dart:157-165`；今日页大号日期 `ui/pages/today/today_page.dart:279-287`（可算页标题/日期） | 代码 + 本轮 README 决定（品牌/页标题/日期保留衬线） | 迁移时明确：搜索片段标题是否改无衬线；日历月标题属「日期」可保留。写进 UI.md 后回改 DESIGN |
| D8 | `docs/DESIGN.md:268` | 录音状态卡的录制点「蓝（`scheme.primary`，呼吸）」 | 状态卡圆点常亮无呼吸；呼吸只在 HUD（`ui/pages/today/recording_status_card.dart:108-119`；`ui/hud/live_hud.dart:158-180`） | 代码 | 文档区分「状态卡常亮」与「HUD 呼吸」 |
| D9 | `ui/hud/live_hud.dart:7-13` 文件头注释 | 悬浮块 = Prism 玻璃 pane（`LiquidGlass` + `LiquidGlassStyle.regular`） | 实际是 `DecoratedBox` 夜墨 0.70 + 描边；真正的玻璃在原生层 | 代码 | 修正注释，避免迁移者去找不存在的 Flutter 玻璃 pane |
| D10 | `AGENTS.md:24`、`:39`；`docs/CONTRIBUTING.md:260-262` | HUD 玻璃只有 tint 质感、无真模糊 | 原生 `behindWindow` 材质由系统实时采样并模糊：`MainFlutterWindow.swift:124-142` | 代码 + PRODUCT | 同 D1；本轮开工前先改这三处，避免实现者按旧口径删原生层 |

补充：`docs/PRODUCT.md:41` 对 HUD 原生玻璃的描述是准确的；冲突在 DESIGN/CONTRIBUTING/AGENTS 三处未回写。`docs/DESIGN.md` 的「蓝/青瓷/青灰」整套 token 在本轮迁移后会整体过期，按阶段 2/3 的 PRODUCT/UI 文档更新，不列为当前代码缺陷。

---

## 六、本轮 UI 迁移的语义约束

> 这一节只定「不能丢什么」，不代替 UI.md 定最终色值/字号。shadcn 的中性 token 由 UI.md 定稿；这里给的是行为与可观察信号。

### 6.1 状态语义矩阵（迁移前必须先统一）

现状同一状态在不同表面颜色不一致，直接换 token 会把分叉带过去。建议先收敛为「形状 + 文字 + 层级」，颜色只保留 destructive 红。

| 状态 | 现状表达 | 现状落点 | 迁移必须保留的可观察信号 | 中性化建议（不依赖色相） |
|---|---|---|---|---|
| 录音中 | 蓝点/蓝计时/蓝淡底 LiveClip；HUD 蓝点呼吸；LiveBadge 蓝底白字 | `today_page.dart:387-399`；`recording_status_card.dart:86`、`:108-150`；`live_hud.dart:220-228`；`triage_badge.dart:69-80` | 文字「录音中」「录制中 · 实时转写」；计时递增；波形；HUD 呼吸；实时字幕 | 实心前景圆点 + 实心前景徽标（反白字）+ 计时用前景色；呼吸保留给 HUD |
| 监听中 | 页头胶囊青瓷、HUD 青瓷、状态卡灰点 | `today_page.dart:393-396`；`live_hud.dart:229-233`；`recording_status_card.dart:109-119` | 文字「监听中」；波形；「检测到人声会自动开始录音」说明 | 空心环状点（描边）+ 次级文字；与录音实心点形成形状差，不用色相 |
| 已暂停/已停止 | 灰点/描边点 + 原因 | `recording_status_card.dart:109-119`、`:206-212`；`live_hud.dart:234-243` | 文字「已暂停/已停止」；暂停原因；开始/继续监听按钮 | 描边点 + 次级文字；暂停横幅用 destructive 只当「失败/需处理」，或中性高对比描边（UI.md 定） |
| 处理中 | 青灰 TonalChip + 转圈 | `triage_badge.dart:42-46`；`clip_card.dart:301-324` | 文字「处理中」；转圈；两行处理说明 | 中性 muted 徽标 + 转圈；不要用红 |
| 待确认 | 蓝 container 徽标；归置 tab 计数；导航角标目前用 dangerInk 红 | `triage_badge.dart:47`；`sort_page.dart:77-84`；`adaptive_scaffold.dart:545` | 文字「待确认」；计数；「是正事/不是正事」按钮；可展开播放 | 描边/accent 徽标；计数角标改中性（红只留给危险，待确认不是错误） |
| 已确认 | 青瓷徽标 + 青瓷确认按钮 | `triage_badge.dart:48-51`；`clip_card.dart:418-432`；`sort_page.dart:322-331` | 文字「已确认 · 正事」；对勾；反悔/删除/重新转写入口 | 填充 secondary/foreground 徽标 + 对勾；确认按钮用中性描边，不出现绿色 |
| 最近删除 | dangerInk 徽标 + 红倒计时 + 红按钮 | `triage_badge.dart:52-55`；`sort_page.dart:442-476`、`:501-513` | 文字「最近删除」；倒计时「N 天后彻底删除」；恢复；彻底删除；二次确认 | 这里保留唯一的 destructive 红；倒计时与危险按钮可用红 |
| 失败/错误 | dangerInk 红字/红图标 | `clip_card.dart:266-298`；`status_badge.dart:37-42`；`summary_page.dart:486-495` | 文字说明 + 重试；不吞错 | 保留 destructive 红；错误是红的合法语义 |
| 选中/当前 | 蓝 primary（导航、日历选中、当前句、进度带、链接/命中） | `adaptive_scaffold.dart:337`；`calendar_panel.dart:250-296`；`segment_detail_page.dart:457`；`speaker_timeline.dart:149-190`；`search_page.dart:612-616` | 选中项可辨；链接/命中可辨；进度带可辨 | 用 shadcn `accent`/`secondary` 底 + 前景色；链接用下划线/加粗；进度带用前景色；焦点环用中性 ring |
| 隐私「本机」 | 青瓷描边/淡底 + 锁图标 | `privacy_flow.dart:100-109`；`summary_page.dart:1109-1191` | 「音频不出第三方」「仅文字」「判定每段自动 · 总结在你点击时」；锁/云图标 | 中性描边块 + 锁图标；本机节点实线、远程节点虚线或不同图标；不要用红色表达「本机安全」 |

**必须避免的迁移错误：**
- 把「监听中」也做成实心前景点——必须与「录音中」有形状差（实心 vs 空心环）。
- 把「待确认」计数角标继续用 dangerInk 红——红只属于删除/错误，待确认是「需要你动手」，不是危险。
- 把「已确认」做成绿色（旧青瓷）——本轮明确无绿色系。
- 把「隐私本机」做成红色或绿色——用图标与文案，不用色相。
- 把「处理中」做成红/橙——它是中性等待。

### 6.2 颜色依赖面（迁移必须逐页处理）

| 页面/组件 | 蓝色（录制/主动/选中） | 青瓷（监听/确认） | 青灰（处理中） | 其他 |
|---|---|---|---|---|
| 主题/按钮 | `theme.dart:23-50` seed/recording/recordingDeep/Ink/On；`:104-120` fromSeed；`:147-161` 按钮主题 | — | — | `theme.dart:52-68` jade/slate/danger；`:78-84` 说话人五色 |
| 外壳/导航 | 品牌图标 `adaptive_scaffold.dart:337`；设置弹窗选中图标 `settings_dialog.dart:253` | — | — | 导航角标 dangerInk `adaptive_scaffold.dart:545` |
| 今天页 | 状态胶囊 `today_page.dart:387-399`；LiveClip 淡底/描边 `:723-728`；警示横幅 `:509-517`；实时字幕 partial `:863` | 监听胶囊 `:393-396` | — | 说话人五色 `:822` |
| 录音状态卡 | 录制点/计时/大按钮 `recording_status_card.dart:86`、`:113-117`、`:153-176`；立即处理 `:228-237` | — | — | 录音中墨黑块 `:80-84` |
| 片段卡 | 判定重试图标 `clip_card.dart:350`；重试暂停徽标 `:541-542` | 处理转圈 `:311`；确认按钮 `:418-432` | 重转写转圈 `:485`；重试中徽标 `:541` | 危险按钮 `:513-525` |
| 归置页 | — | 确认按钮 `_jadeButtonStyle` `sort_page.dart:653-665` | — | 危险倒计时/按钮 `:442-476`、`:670-682` |
| 总结页 | 周打点 `summary_page.dart:383-384`；未配模型引导 `:413-415`；生成中当前步 `:730`；链接 `:827`；alert important `:879` | 生成完成对勾 `:730`；checkbox `:855`；alert tip `:876`；隐私面板 `:1121`、`:1159-1161` | alert note `:874` | alert warning/caution danger `:881-882`；错误 `scheme.error` |
| 搜索页 | 命中计数 `search_page.dart:495`；命中高亮 `:612-616` | — | — | — |
| 引导页 | 当前步骤数字 `onboarding_page.dart:201`、`:217` | 已完成步骤/已授权 `:172`、`:204`、`:520-528` | — | — |
| 模型页 | 推荐 tag/下载状态 `model_setup_panel.dart:164-171`、`:263-265`、`:446-451` | 环境 ok/已装/使用中 `:168-169`、`:243`、`:841`、`:905` | — | 空间不足/源不可达 danger `:164-171` |
| 日历 | 选中实心/今日细环 `calendar_panel.dart:250-296` | 有记录小点 `:258` | — | — |
| 片段详情 | 当前句淡底 `segment_detail_page.dart:457`；音源/倍速 | — | — | 说话人标签 `speakerColor` `:408-414` |
| 隐私流向图 | 远程节点描边 `privacy_flow.dart:115` | 本机节点 `:104-108`；「仅文字」` :152` | — | — |
| 波形/光标 | 波形 `live_waveform.dart:83-87`；打字光标 `blinking_caret.dart:53` | — | — | — |
| HUD | 录制点/计时/置顶 `live_hud.dart:220-228`、`:348` | 监听点 `:229-233` | — | 夜墨纱/描边 `:290-295` |

> 说明：上表是依赖面清单，不是要求逐行替换成同一个 token。shadcn 的 `primary` 在中性主题下是近黑/近白，适合承接「录制与主动」；`accent` 承接 hover/选中；`muted` 承接处理中；`destructive` 只给删除/错误。
>
> 另有一处不在 UI 代码内的蓝：应用图标生成器 `apps/today_echo/tool/gen_icons.py:27` 的 `WAVE_RGB = (0x3B, 0x82, 0xF6)`。「去掉全部蓝色」若包含品牌图标，需重生成 macOS/Android 全套图标；托盘图标是 template image（黑/白），不受影响。

### 6.3 玻璃档位设置的依赖面与处置建议

**现状依赖面：**

| 层 | 落点 | 说明 |
|---|---|---|
| 偏好模型 | `services/ui_prefs.dart` 的 `GlassMode` / `UiPrefs.glassMode`（JSON 字段 `glass`，默认 `standard`） | 旧值需要兼容读取 |
| Provider | `ui/providers/ui_prefs_provider.dart:22-44`、`:72-76` | `glassModeProvider`、`liquidGlassOf` |
| 应用根 | `ui/app.dart:46`、`:90-109` | `PrismApp(liquidGlass:)` |
| 设置 UI | `ui/pages/settings/settings_sections.dart:798-826` | 外观分组「玻璃档位」三档 |
| HUD | `ui/hud/hud_sub_app.dart:69-76` | 固定 `LiquidGlassQuality.standard`，不跟设置 |
| 测试 | `test/ui_prefs_test.dart:90-110`；`test/settings_page_test.dart:444-464` | 三档映射、默认 standard、落盘、切档 |
| 文档 | PRODUCT.md:41；DESIGN.md:317-321 | 本轮迁移后会整体过期 |

**建议：删除「玻璃档位」设置行与 `GlassMode` 驱动，保留 `textScale`。** 理由：

1. shadcn_ui 没有 LiquidGlass，主界面全部改为不透明中性表面后，这个三档开关不会再产生任何视觉变化——留着就是死控件，违反「每个设置必须有效」。
2. HUD 的原生毛玻璃是窗口层能力，不是用户可调的 Flutter 材质；不应把它伪装成同一个「玻璃档位」。
3. `ui_prefs.json` 里旧 `glass` 字段可忽略读取（不迁移、不报错），避免旧用户启动失败；`textScale` 原样保留。
4. 若未来要做「材质/密度」设置，另起一个真实有效的设置项，不复用玻璃档位。

> 这是本轮产品定义要落进 PRODUCT.md 决策记录的一条；不涉及代码实现细节。若总指挥认为应保留一个「HUD 毛玻璃开关」，那是新设置，需单独定义生效范围（HUD 子窗独立 engine 需通道推送），不建议本轮加。

### 6.4 导航侧栏/dock 的几何与测试契约

**必须保留的几何与行为：**

| 项 | 现状 | 落点 |
|---|---|---|
| 断点 | 840：`isMobile = width < 840`；839 dock、840 侧栏 | `ui/widgets/page_layout.dart:8`；`ui/adaptive/app_view_scope.dart:36-38`、`:49`；测试 `test/adaptive_test.dart:47-59` |
| 桌面侧栏 | 4 个 destination（今天/归置/总结/搜索）+ 左下角设置按钮；设置不占 Tab | `ui/adaptive/adaptive_scaffold.dart:188-193`、`:247-255`；测试 `:168-189` |
| 窄屏 dock | 5 个 destination（追加设置） | `ui/adaptive/adaptive_scaffold.dart:277-283`；测试 `test/router_test.dart:52-62` |
| 展开/收缩 | 展开 220；收缩 `max(48, windowControls.width)`；250ms；macOS 实际 70 | `ui/adaptive/adaptive_scaffold.dart:47`、`:56-57`、`:208-212`；`app_view_scope.dart:53`；测试 `test/adaptive_test.dart:79-114` |
| 品牌区 | 高 56；图标 + 衬线产品名；内容宽 < 90 只留图标；动画中间帧不溢出 | `ui/adaptive/adaptive_scaffold.dart:325-378`；测试 `:116-148` |
| 设置入口 | 左下、图标+文字；内容宽 < 150 只留图标；Key `sidebar-settings` | `ui/adaptive/adaptive_scaffold.dart:391-433`；测试 `:150-189` |
| 计数角标 | 归置=待确认数；总结=当天无总结时的已确认段数；桌面按 `_sidebarItemSize/_gap` 推算，dock 按 `(W-58)/count` 推算；Key `side-nav-badge-i` / `dock-badge-i` | `ui/adaptive/adaptive_scaffold.dart:442-562`；测试 `:206-264` |
| dock 避让 | 正文底部 padding = `NavigationDock.insetOf(context)`，避免内容被浮动 dock 盖住 | `ui/adaptive/adaptive_scaffold.dart:286-292` |
| 浮动 dock 几何 | 两侧 21、条内 padding 4、最小 lens 84；角标按 `(W-58)/count` 与 closed 档回退 | `ui/adaptive/adaptive_scaffold.dart:79-82`、`:491-527` |
| 内容壳 | `IndexedStack` 保 5 个 Tab 状态（含设置页） | `ui/adaptive/adaptive_scaffold.dart:169-174`；`test/app_shell_test.dart:51-77` |
| 页面宽判断 | `page_layout.isWideContent` 仍用 `MediaQuery.sizeOf`（与 ViewScope 双源，刻意保留） | `ui/widgets/page_layout.dart:22-23`；DESIGN.md:119 已记录 |

**迁移注意：**

- 侧栏/dock 在 shadcn_ui 里没有对应组件，需要应用侧重建；重建时不要把 4 项改成 5 项，也不要把设置入口做成第六个 destination。
- 角标位置现在依赖 prism 库常量（`adaptive_scaffold.dart:49-82`）；换成自绘导航后，位置公式可以简化，但测试锚点（`side-nav-badge-1/2`、`dock-badge-1`）必须保留或同步改测试，不能让角标落到相邻项上。
- 桌面设置入口的 Key `sidebar-settings` 被 `test/adaptive_test.dart:150-166`、`test/router_test.dart:25-50`、`test/app_shell_test.dart:147-159` 多处使用；迁移时保留这个 Key 最省事。
- 弹窗形态的设置（960×640、左列 176、右栏内容、`settings-dialog-content`、`settings-dialog-close`）是现有测试契约；若改用 shadcn `ShadDialog`，需保留同尺寸/Key 或同步改测试。
- 840 断点不要改成 shadcn 默认 breakpoint；产品的双栏/单栏、桌面弹窗/全屏设置都挂在这个值上。

### 6.5 HUD 的窗口机制与视觉层边界（红线）

**窗口机制（一律不动）：**

| 机制 | 落点 | 为什么不能动 |
|---|---|---|
| 子窗入口分流 | `main.dart:73-78`；`hud_window_protocol.dart` | HUD 是同进程独立 engine，`hud:` 参数决定跑 `runHudSubApp` |
| 原生一次配置 | `MainFlutterWindow.swift:95-182` | borderless、透明、floating、全屏可见、插件注册都在原生回调一次配齐 |
| 透明三处清黑 | `MainFlutterWindow.swift:108-123` | 只清窗口层会被 Flutter 视图烤成不透明黑 |
| 一次创建 + show/hide | `hud_window_keeper.dart:140-170` | 反复 create/destroy 有上游 #484 句柄泄漏 |
| 就绪握手 + 补快照 | `hud_window_keeper.dart:112-138`、`:172-179` | create 返回 ≠ 子 engine 就绪，早期推送会丢 |
| startDrag → performDrag | `live_hud.dart:271-286`；`MainFlutterWindow.swift:159-181` | 不开 `isMovableByWindowBackground`，否则 tap 误触按钮 |
| 点本体不恢复 | `live_hud.dart:276-286` | 恢复只走右下「打开主窗口」；2026-11-11 用户定 |
| 置顶 pin | `live_hud.dart:132-151`、`:338-359`；`MainFlutterWindow.swift:173-177` | 默认 floating；开始监听重置为置顶 |
| 静音/暂停原因 | `live_hud.dart:371-379` | 暂停时字幕区优先显示原因 |
| 字幕滚动跟随 | `live_hud.dart:100-121`、`:249-265`、`:400-434` | 贴底自动跟随；上滚暂停、回底恢复 |

**视觉层边界：**

- 原生层：`NSVisualEffectView`（`behindWindow`、`.hudWindow`、`darkAqua`、圆角 16）垫在 Flutter view 下方，由系统实时模糊桌面。
- Flutter 层：只画内容 + 夜墨 `0.70` 纱 + 1px 描边；不要再叠一层不透明页面背景。
- HUD 根必须透明：现有 `hud_sub_app.dart:89-105` 用 `home: null` + `prism.HomeRoute`（透明 settled fill）避免路由铺底；换成 shadcn 壳后必须验证根不画 `background`，否则整窗变矩形。
- 不要给 HUD 加投影（`hasShadow = false`）；不要用 Flutter 模糊替代原生玻璃；不要改 270×270 尺寸除非重新量过内容溢出。
- HUD 永远暗色，不跟随系统亮色；`textScale` 目前不生效（A7），迁移时二选一处理。

### 6.6 迁移时必须保留的清单（M1–M15）

| # | 必须保留 | 说明/落点 |
|---|---|---|
| M1 | 主线全部状态文案 | 监听中/录音中/已暂停/已停止/处理中/待确认/已确认 · 正事/最近删除/录制中 · 实时转写；l10n ARB 是源 |
| M2 | 状态可区分性 | 录音实心点、监听空心环、处理中转圈、已确认对勾、最近删除红；不能只靠灰阶深浅 |
| M3 | 关键 Key/测试锚点 | `toggle-listening`、`card-finish-segment`、`hud-finish-segment`、`hud-restore`、`hud-pin-toggle`、`sidebar-settings`、`settings-dialog-content`、`settings-dialog-close`、`confirm-clip`、`reject-clip`、`unconfirm-clip`、`retranscribe-clip`、`recover-clip`、`purge-clip`、`search-field`、`search-include-trashed`、`summary-today`、`generate-now`、`generate-weekly`、`glass-mode`/`text-size`（若保留）、`side-nav-badge-*`、`dock-badge-*` |
| M4 | 导航契约 | 840 断点；桌面 4 项 + 左下设置；窄屏 5 项；展开 220/收缩 max(48,70)；角标位置；textScaler 1.6 不溢出 |
| M5 | HUD 窗口机制 | 见 §6.5；原生层不能删、透明根不能破、创建/显示复用不能改 |
| M6 | 文字大小 | 五档（跟随系统/0.85/1.0/1.25/1.5），null = 跟随系统，钳制 0.85–1.6，即时生效、持久化；所有页面在应用 1.5 × 系统 2.0 下不溢出 |
| M7 | 隐私边界 | 音频本机；正式转写默认本机；远程 ASR 默认关；判定每段自动、总结点击才发；只发文字/术语表，不发音频/路径；检查更新只带版本与平台 |
| M8 | 就地交互 | 今天/归置卡片内就地播放、不跳页；单实例播放互斥；搜索结果点命中句进详情并定位；收起卡片即暂停 |
| M9 | 危险操作 | 彻底删除二次确认；重新生成覆盖前确认；最近删除可恢复；已确认可反悔 |
| M10 | 空/加载/错误态 | 今日空态区分「没录音/分类下无片段」；归置两 tab 空态；搜索建议/无结果；总结三态；设置加载/错误；模型下载失败 |
| M11 | 字体角色 | UI 无衬线 + 中文回退；品牌/页标题/日期衬线；数字/时间戳等宽 tabular；衬线资产仍是 NotoSerifSC |
| M12 | 平台差异 | macOS 托盘 + HUD + 关窗驻留；Android 前台服务 + 无 HUD + 底部 dock；设置桌面弹窗/窄屏全屏 |
| M13 | 明暗 | 主窗跟随系统亮暗；HUD 永远暗色；两套主题都不得出现蓝/青瓷/青灰 |
| M14 | 组件语义 | shadcn 的 `primary` 不再等于蓝；focus ring 中性；Material 默认蓝/紫/绿不得从 gpt_markdown 或 material_ui 漏出 |
| M15 | 测试行为 | 现有行为测试尽量不改断言；只改「Prism 类型/颜色」这类实现细节断言（见 §八） |

### 6.7 本轮迁移的 P0/P1 风险（与现状断点分开）

| 风险 | 等级 | 触发点 | 兜底 |
|---|---|---|---|
| 新根壳给 HUD 铺了不透明背景，透明窗变黑矩形 | 迁移 P0 | `ShadApp`/`MaterialApp` 默认 `ColoredBox`；HUD 根换了路由 | 保留 `HomeRoute` 透明方案或显式透明根；真机截图验四角 alpha |
| 原生 `NSVisualEffectView` 被按旧文档删掉 | 迁移 P0 | DESIGN/CONTRIBUTING/AGENTS 仍写「HUD 不用玻璃」 | 以 PRODUCT.md:41 + 代码为准；开工前先改文档 |
| 去蓝后录音/监听/待确认分不清 | 迁移 P0 | 只把 primary 换成灰、不补形状 | 先落 §6.1 状态矩阵与样张，再改页面 |
| 重写侧栏把 4 项改成 5 项，或丢了 840/70px 契约 | 迁移 P1 | shadcn 无 NavigationSidebar/Dock，需自绘 | 以 §6.4 测试契约逐条验收 |
| 应用级文字大小在新壳失效 | 迁移 P1 | `ShadApp` 不认 `PrismApp.textScale` | 在根上用 `MediaQuery.withClampedTextScaling` 或等价实现；跑 `text_scale_test` |
| gpt_markdown 落回 Material 默认紫/蓝 | 迁移 P1 | 新壳没有 Material Theme 祖先或主题接错 | 用 gpt_markdown 1.4.1 的 material_ui 底座 + 显式 `GptMarkdownTheme`；明暗各跑 |
| 玻璃档位变成无效控件 | 迁移 P1 | 主界面不再有玻璃 | 删除该行与 provider，保留 textScale；旧 JSON 忽略 `glass` |
| 字体决策落不了地 | 迁移 P2 | `assets/fonts/` 只有 NotoSerifSC/JetBrainsMono，没有 Geist | 先落 Geist 资产或改用系统无衬线；中文回退必须显式 |
| 说话人五色在中性化后撞色/难辨 | 迁移 P2 | `EchoColors.speakerPalette` 五色；`speaker_timeline`/clip/sort/today 共用 | 改五级中性灰或「灰阶 + 字重/标签」；保证卡片上 ≥4.5:1 |
| 计数角标继续用红，违背「红=危险」 | 迁移 P2 | `adaptive_scaffold.dart:545` dangerInk | 改中性角标；红只给删除/错误 |
| HUD 文字大小不跟随设置 | 迁移 P2 | 独立 engine 未接偏好 | 通道推 textScale 或明确固定并写进 UI.md |
| 两个入口的设置分组漂移 | 迁移 P2 | 桌面弹窗与窄屏全屏共用 `buildSettingsSection`，重写时容易分叉 | 继续共用同一批构建函数；分组清单单源 |

---

## 七、主线验收标准（阶段 5 走查逐条验）

> 写法：用户做 A 后看到 B。走查员按顺序走，尽量用真机（macOS 至少；Android 有模拟器/真机则各一遍）。

| # | 环节 | 验收标准（可观察） | 关联异常 |
|---|---|---|---|
| L1 | 首次打开 | 用全新数据目录启动 → 看到三步引导第 1 步「隐私说明」；隐私流向图在窄窗纵向、宽窗横向都完整可见；界面没有蓝/青瓷/青灰；点「我知道了，继续」进入第 2 步 | E1 |
| L2 | 授权 | 第 2 步未授权时「下一步」禁用；点「授权麦克风」并在系统弹窗允许 → 行尾出现「麦克风已授权」，下一步可点；通知拒绝也能继续 | E2 |
| L3 | 模型 | 第 3 步显示环境检查（内存/剩余空间/下载源）与推荐档；点默认档「下载」→ 文件清单从「待下载」变「下载中/已完成」，进度条与字节数变化；装完出现「开始使用」；点击后进入主壳，状态为「监听中」，macOS HUD 浮出 | E1/E3/E4 |
| L4 | 常驻与恢复 | 监听中关闭主窗 → 窗口消失、Dock 图标消失、菜单栏图标仍在；托盘「打开主窗口」恢复；重启 App → 按上次意图自动回到「监听中」（用户主动停止过则不恢复） | E10 |
| L5 | 录音与收尾 | 对麦克风说话 → 状态从「监听中」变「录音中」，状态卡计时递增，HUD 呼吸点出现；停止说话 3 分钟或点「结束本段」→ 回到「监听中」，新片段出现在今天时间线 | E5/E7 |
| L6 | 实时字幕 | 录音中主窗 LiveClip 与 HUD 显示转写行；未定稿行更亮且有光标，已定稿行次级色；HUD 新行自动滚到底，上滚后暂停跟随，回底恢复 | E4 |
| L7 | 处理与状态 | 片段结束后卡片显示「处理中」（中性、转圈），完成后变「待确认」；导航角标出现且为中性色（不是红/蓝）；处理失败卡片显示原因和「重试」 | E8 |
| L8 | 归置 | 点「归置」→ 两个 tab「待确认 N / 最近删除 N」，列表最新在前；展开待确认行可就地播放；点「是正事」→ 状态变「已确认 · 正事」并退出待确认列表；点「不是正事」→ 进最近删除，「今天 → 全部」不再显示 | E9 |
| L9 | 总结 | 未配置大模型时总结页显示引导卡；点「去配置」→ 打开设置的大模型分组；配置后点「生成今天总结」→ 三步动画后出现 Markdown；失败显示人话错误；点「重新生成」先确认；周视图「生成本周回响」同理；等到 22:00 不会自动生成 | E8 |
| L10 | 隐私 | 总结页隐私面板可见「发送文字/术语表、不发送音频/路径」四项；首启与设置「隐私」的流向图同样可见；音频与转写不出本机（除非用户显式开启远程转写） | E3 |
| L11 | 搜索 | 输入任意 ≥3 字词 → 300ms 后按天分组显示命中；命中词为前景色加粗/淡底（不是蓝）；点命中句 → 片段详情并定位播放；「包含最近删除」默认关，打开后能搜到刚删片段；翻到底显示「没有更多结果了」 | E6 |
| L12 | 长期留存 | 最近删除行显示「N 天后彻底删除」倒计时（红）；点「恢复」回待确认；点「彻底删除」先二次确认，确认后记录消失；保留策略到期清音频、文字与总结仍在 | E7/E9 |
| L13 | 迁移专项 | 宽度 839 → dock 5 项，840 → 侧栏 4 项 + 左下设置；桌面点设置弹双栏弹窗、窄屏切设置 tab；应用文字 1.5 × 系统 2.0 下所有页面不溢出；HUD 四角透明、背后桌面可见毛玻璃、可拖、点本体不恢复、pin 可切换；亮/暗两主题都无蓝/青瓷/青灰，红色只出现在删除/错误 | E2/E10 |

---

## 八、建议的实现优先级

> 核心原则：**先定语义，再定壳，再换页面；高频主路径先做，低频设置后做；HUD 与导航先做，因为风险最高、返工最贵。**

### 第 0 批（动代码前，产品/UI 定稿）

1. 在 PRODUCT.md/UI.md 落 §6.1 状态语义矩阵：录音、监听、处理中、待确认、已确认、最近删除、错误分别用什么形状/层级/文字；确认「唯一彩色 destructive 红」的边界。
2. 决定玻璃档位：建议删除「玻璃档位」行与驱动，保留文字大小；旧 `ui_prefs.json` 的 `glass` 字段忽略。
3. 决定衬线范围：品牌/页标题/日期保留；搜索片段标题、日历月标题是否保留，写进 UI.md。
4. 决定 HUD 文字大小：跟随应用设置，还是明确固定（写进 UI.md 与验收）。

### 第 1 批（地基，先跑通一个空壳）

5. 新主题根：shadcn 中性 token、亮/暗、无蓝/青瓷/青灰、focus ring 中性；`ShadApp` 或自组根。
6. 应用级文字大小：在根上实现等价 `textScale`，保留五档、默认跟随系统、钳制 0.85–1.6、即时生效。
7. 字体：UI 无衬线 + 中文回退；品牌/页标题/日期衬线；数字等宽；补 Geist 资产或改系统无衬线。若「全量去蓝」包含品牌图标，同步重生成 `apps/today_echo/tool/gen_icons.py` 的全套图标。
8. HUD 透明根：先用最小内容验证「原生玻璃 + 透明窗 + shadcn 内容」不破；这是最高风险，越早越好。
9. 迁移测试壳 `helpers.pumpPage`/`pumpApp`：从 PrismApp 换成新根，保留 Key 与行为断言。

### 第 2 批（高频主路径 + 导航）

10. 共享状态组件：`TriageBadge`/`StatusBadge`/`LiveBadge`/状态胶囊/HUD 状态点/说话人标签，全部按 §6.1 收敛。
11. 导航壳：桌面侧栏（4 项 + 左下设置 + 角标）、窄屏 dock（5 项 + 角标）、840 断点、展开/收缩与文字放大不溢出。
12. 今天页 + 录音状态卡 + HUD 内容：状态、计时、波形、实时字幕、结束本段、暂停原因、就地播放。
13. 先跑 `adaptive_test`、`today_page_test`、`recording_status_card_test`、`live_hud_test` 的行为断言。

### 第 3 批（终点链路）

14. 归置页 + ClipCard + 片段详情：待确认展开/就地播放/确认/拒绝、最近删除倒计时/恢复/彻底删除、重新转写。
15. 总结页：日/周切换、未配模型引导、三态、Markdown 渲染（gpt_markdown 显式主题）、隐私面板、重新生成确认、飞书链接。
16. 跑 `sort_page_test`、`summary_page_test`、`segment_detail_test`。

### 第 4 批（低频页与横切）

17. 搜索页：搜索框、建议、按天分组、命中高亮（非蓝）、分页。
18. 设置页/设置弹窗：12 个分组、外观（仅文字大小）、存储、更新、关于、LLM 供应商域；保持两入口共用构建函数。
19. 首启引导 + 模型页：三步、权限、环境检查、下载清单、实时字幕模型。
20. 弹窗/Banner/Sheet 全面替换：统一 shadcn Dialog/Sheet/Sonner 或等价；保留既有 Key 与危险确认语义。

### 第 5 批（收尾）

21. 删除 `prism_ui` 依赖与 36 个文件的 import；清理 `uses-material-design` 若不再需要。
22. 测试清理：`theme_test.dart` 的蓝色断言、`live_hud_test.dart:100` 的青瓷断言、`adaptive_test.dart` 的 Prism 类型断言、`app_shell_test.dart` 的 Prism 壳断言、`settings_page_test.dart` 的玻璃档位断言；行为断言保留。
23. 文档回写：PRODUCT/DESIGN/CONTRIBUTING/AGENTS 的 Prism/蓝/玻璃档位/HUD 旧描述；本轮以 UI.md 与代码为准。
24. 真机走查：macOS 透明窗四角 alpha、HUD 毛玻璃、拖拽/tap、840、双主题、文字 2.0；Android dock/全屏设置/后台录音界面。

---

## 九、out_of_scope 与需要下游接手的事项

- **out_of_scope（工程实现）**：shadcn_ui 接入、原生 Swift 窗口代码改动、gpt_markdown 主题接线、测试壳重写、依赖清理、性能懒加载。这些由 loop-architect / loop-dev 在 TECH.md 与实现批次处理。
- **out_of_scope（文档回写）**：DESIGN/CONTRIBUTING/AGENTS/PRODUCT 的旧 Prism 描述更新，由 docs-sync 在阶段 3/6 按 UI.md 回写；本文件只记录不一致，不改现有文档。
- **out_of_scope（产品范围）**：导出/导入（A12）、待确认提醒（A6）、总结进度/取消（A13）、首启跳过模型（A2）——均建议进 BACKLOG，不在本轮 UI 迁移中扩范围。
- **需在阶段 2/3 文档落定的决策**（推荐已给，不阻塞本体检，也不在这里向用户提问）：
  1. 玻璃档位删除还是保留（推荐删除，保留文字大小）。
  2. 搜索片段标题、日历月标题是否保留衬线（推荐：日历月标题保留，搜索片段标题改无衬线）。
  3. HUD 文字大小跟随应用设置还是固定（推荐：跟随，但需通道推送；若实现成本高，固定并在 UI.md 写明）。
  4. 待确认角标是否改中性（推荐改；红只给危险）。

---

## 十、AUDIT 摘要

- **主线**：完整，现状可用；从首启到总结再到搜索均有代码落点与行为测试。
- **现状 P0**：无。
- **现状 P1**：首启麦克风被拒无直达系统设置（A1）；首启模型必须联网装完（A2，延续上轮）。
- **最靠近终点的缺口**：总结页片段流错误被伪装成「没录到」（A4）；总结生成无实际进度/预计时间（A13）。
- **本轮最大迁移风险**：HUD 原生玻璃/透明窗被新壳破坏（D1/D10）；去蓝后状态不可辨（§6.1）；侧栏 4/5 与 840 契约丢失（§6.4）。
- **最先做**：状态语义矩阵 → 新主题根 + 文字大小 + HUD 透明根 → 共享状态组件 → 导航壳 → 今天/状态卡/HUD → 归置/总结 → 搜索/设置/引导/模型 → 清理与走查。
