# 今日回响 · 文档-代码一致性核对（CONSISTENCY）

- 核对日期：2026-10-19
- 对象：`docs/PRODUCT.md` vs 当前工作区代码（分支 `fix/audit-verification`，含本轮未提交修复，以工作区为准）
- 方法：只读代码与文档，逐条对照 PRODUCT.md 声明与 `文件:行号` 证据；复核 `docs/product/AUDIT.md` 第五节全部「已修」声明；不改任何业务代码与三文档
- 范围：派发优先级 1（PRODUCT.md 全文）+ 2（AUDIT 第五节 13+6+1 条声明）+ 3（本轮新行为缺口）

---

## 一、总结论

**核心行为与 PRODUCT.md 一致；发现 2 处文档与事实不符、2 处已知文档缺口未补、2 处过程文档过期/缺登记、2 处轻微漂移（共 8 条，其中 5 条建议改文档、3 条低优先级）。**

体检声明的核心修复经代码复核全部真实落地：引导完成即监听、跨重启恢复、Android 运行期对账、22:00 自动总结已不再发生、静音 3 分钟、无 Key 引导卡、判定 3 次重试上限、历史补生成、彻底删除确认、最近删除天数可调、录后降噪口径、实时字幕、maxTokens 128000、磁盘恢复连续两次判据——逐条有代码证据（见第四节）。

最需要动的是两处：PRODUCT.md:58 的「未跑过测试/本机缺 SDK」尾注已与事实相反（本机工具链齐全、编译与 376+ 项测试已通过、真机冒烟进行中）；PRODUCT.md:44 的「仅充电时处理（默认关）」与 Android 首启默认 true 仍是已知矛盾且 BACKLOG 漏登记。

---

## 二、不一致清单（按优先级）

| 编号 | 位置 | 文档说 | 实际是 | 建议（二选一） |
|---|---|---|---|---|
| C-1 | PRODUCT.md:58（Evidence 尾注） | 「**2026-10-19 的修复未在本机跑过 analyze / test**（本机缺 Flutter/Dart SDK 与 Xcode）」 | 本机工具链齐全（CONTRIBUTING.md:26：stable 3.47.7、Xcode、CocoaPods 均在，analyze/test/build 可直接执行）；本轮修复已完成编译与 376+ 项测试，真机冒烟进行中（派发信息） | **改文档**：删掉该尾注或改写为实际验证状态（analyze 零告警、376+ 测试通过、真机冒烟结果以走查记录为准）。理由：这是对验收者的关键交代，现状会误导「未验证」 |
| C-2 | PRODUCT.md:44（处理时机） | 「自动后处理可设『仅充电时执行』（**默认关**）」 | Android 首次启动默认 **true**（app_bootstrap.dart:56-57 `firstLaunchSettings`，注释注明移动设备电量敏感）；macOS 默认 false | **改文档**：写「桌面默认关；Android 首启默认开（移动设备电量敏感），设置里可改」。理由：平台差异是刻意的产品决策（代码注释已说明），改代码统一会丢掉合理差异。AUDIT 体检时已标「未统一，进 BACKLOG」，至今未动 |
| C-3 | PRODUCT.md 全文（界面分区 L25 未提） | 五页面：今天/归置/搜索/总结/设置；无 HUD | 录制时会弹出 HUD 独立状态小窗（windowing 构建）：hud_window_root.dart、hud_window_transition.dart；CONTRIBUTING.md:37-49 有完整技术备注 | **改文档**：体检时已列为建议、仍未补。在 L25 界面分区或 Operating Context 补一句「录制时可弹出 HUD 状态小窗（独立小窗，windowing 构建）」。理由：HUD 是用户可见的产品行为，不是纯技术细节 |
| C-4 | PRODUCT.md:22（总结链路） | 「用户点击『总结』时才发生」，未列点击入口 | 除总结页按钮外，macOS 菜单栏托盘也有「立即生成今日总结」入口（desktop_shell.dart:76、:145 → app_bootstrap.dart:447-454） | **改文档**：补半句「点击入口：总结页按钮，或菜单栏托盘的『立即生成今日总结』」。理由：同为用户点击、不违反红线，但文档说「点击时才发生」却不写入口在哪，读者无法验收 |
| C-5 | docs/product/BACKLOG.md | （全文 9 条，无此条） | AUDIT.md:126 声称「Android 首启默认 true → 未统一，**进 BACKLOG**」，但 BACKLOG.md 未登记 | **补登记**：随 C-2 一并解决——若按建议改文档（如实写平台差异），则 C-2 不再是「未统一」，无需登记；否则补一行 BACKLOG |
| C-6 | docs/product/AUDIT.md:150（§六-14） | 「本轮所有代码改动均未编译、未跑测试（本机无 Flutter/Dart SDK 与 Xcode）」 | 同 C-1：已编译、已测试（376+），工具链在 | **更新 AUDIT**：该条已过期。AUDIT 头部有「修复状态（2026-10-19 晚）」注记但 §六-14 没跟着更新。由总指挥统一改（本报告不直接动 AUDIT） |
| C-7 | PRODUCT.md:35（Operating Context） | 「关窗在 **windowing 构建下**最小化到 Dock」 | windowing 轨道确实最小化到 Dock（CONTRIBUTING.md:45）；stable 轨道实际是 `windowManager.hide()` 隐藏窗口（desktop_shell.dart:174-175、app_bootstrap.dart:423-425 按 `isWindowingRuntimeAvailable` 分流） | 低优先级，**可不改**：产品正轨是 windowing，PRODUCT 只写正轨口径成立；若求完整可补半句「stable 构建下关窗为隐藏」 |
| C-8 | 代码注释漂移（非 PRODUCT 问题，交总指挥） | — | ① triage_service.dart:19-23 注释仍说「设置模型尚无该字段（后续版本加入），当前以常量兜底」——实际 `AppSettings.trashRetentionDays` 已存在且已接线（app_bootstrap.dart:274,280）；② app_settings.dart:9-10 `summaryHour=22`/`summaryMinute=0` 字段残留，无任何使用方（设置页控件已删、调度器未装配），也未注释保留意图 | **改代码注释/清理**：① 改注释为现状；② 删字段或加注释说明保留意图（SummaryScheduler 类的保留在 app_bootstrap.dart:190 已有注释，字段没有） |

---

## 三、AUDIT 第五节声明复核表

### 3.1 「文档超前」13 条

| # | 声明 | 结论 | 证据 |
|---|---|---|---|
| 1 | 实时降噪 → 已改文档（录完后降噪 + 文案与隐私流向图） | **成立** | PRODUCT.md:15「片段录完后统一降噪」、:20 口径修正注；代码 post_processor.dart:103-126（先降噪，转写与分离用降噪版，失败回退原始）；privacy_flow.dart:1 已是「麦克风 → 降噪后音频 → 本机」；l10n 无「实时降噪」残留 |
| 2 | 3 分钟静音 → 已改代码默认值 | **成立** | recorder_config.dart:11 `silenceTimeout = Duration(minutes: 3)`；app_settings.dart:8 `silenceTimeoutMinutes = 3`（设置页 1–30 分钟可调） |
| 3 | 只在点击时总结 → 已删自动调度 | **成立（行为层面）** | app_bootstrap.dart:189-190 调度器不再实例化，仅留注释；设置页改为说明行（settings_page.dart:367-379，文案「只在你点击时生成/不会定时自动生成」app_zh.arb:131-132）；托盘与总结页入口均为用户点击。残留见 C-8②（字段与类未删，行为已删） |
| 4 | 关窗隐藏到托盘 → 已改文档（windowing 最小化到 Dock） | **成立** | PRODUCT.md:35；CONTRIBUTING.md:45；app_bootstrap.dart:423-437 分流。stable 轨道差异见 C-7 |
| 5 | 录音时阻止休眠 → 已接线 SleepGuardWatcher | **成立** | app_bootstrap.dart:391-395（`sleepGuard.observe(recorder.current)` + 状态流订阅；macOS IOPMAssertion，其余 Noop） |
| 6 | 开机自启 → 显式应用 | **成立** | app_bootstrap.dart:412-413「装配完成后显式应用一次（幂等）」+ :398-411 watch 同步 |
| 7 | 空间恢复自动续听 → DiskWatchdog.onRecovered | **成立** | app_bootstrap.dart:313-320（`pausedForDisk` 标记 + `startListening`）；pipeline_orchestrator.dart:160 `recoverStreak = 2`、:196-203 连续两次高于阈值才恢复——与 PRODUCT.md:37「连续两次检查」逐字一致 |
| 8 | 最近删除可调 → 读设置 | **成立** | app_settings.dart:20 `trashRetentionDays = 30`；app_bootstrap.dart:274,280 `trashDays: () => settings.trashRetentionDays`；设置页 Stepper 1–90 天步进 5（settings_page.dart:546-559）。注释漂移见 C-8① |
| 9 | 总结输出结构 → 以 prompt_builder 为准 | **成立** | PRODUCT.md:22 四段结构与 prompt_builder.dart:98-108（一句话概览→时间段事件→三级判别待办→值得记住的信息）一致；标题「今日回响 · 日期」见 #12 |
| 10 | 首启 3 步即可用 → 引导完成即监听 | **成立** | onboarding_page.dart:39-47 `_finish()` 写 `onboardingDone=true` 后 `unawaited(...startListening())`，注释引产品承诺 |
| 11 | 飞书可选发布 → 未修（BACKLOG） | **成立（如实标注）** | PRODUCT.md:54「未定：飞书与智谱的真实联调」；代码有实现但未联调（daily_summary_service.dart:95-110）；BACKLOG.md 有「生成后补发按钮」条目。文档没有夸大，声明成立 |
| 12 | 标题「日期 · 今日回响」→ 已改文档（实际「今日回响 · 日期」） | **成立** | daily_summary_service.dart:60 `title = '今日回响 · $dateLabel'`；空态与通知同用此标题（:64,:117） |
| 13 | 关窗不中断录音 → 已由最小化语义覆盖 | **成立** | 同 #4：关窗不销毁进程，监听与录音继续（托盘/前台服务常驻） |

### 3.2 「代码超前 / 文档未写」6 条

| # | 声明 | 结论 | 证据 |
|---|---|---|---|
| 1 | 每日自动总结、设置页「总结时间」→ 已删代码 | **基本成立（行为已删，代码有残留）** | 装配层无调度（app_bootstrap.dart:189-190）、设置页控件已删（settings_page.dart:370-371 注释明说）；残留：`AppSettings.summaryHour/summaryMinute` 字段（app_settings.dart:9-10）与 `SummaryScheduler` 类（echo_core/src/summary/summary_scheduler.dart:19，仅测试引用，app_bootstrap 注释声明保留意图）→ C-8② |
| 2 | 历史日期只读 → 已改代码（可补生成） | **成立，且文档已跟上** | summary_page.dart:107「历史日期也允许补生成」、:423 `sumGenerateForDay`「补生成这天的总结」；PRODUCT.md:22「历史日期同样可以补生成」已写 |
| 3 | 过滤 chips「全部」隐藏最近删除 → 文档未写（保留行为） | **声明成立，但行为描述已过期** | 当前归置页是两个 tab（sort_page.dart:27 `int _tab = 0; // 0 待确认 / 1 最近删除`），已无 chips——AUDIT 该条描述的是体检时 UI。PRODUCT 不需要写（UI 交互细节不进 PRODUCT，符合仓库分工）；AUDIT 表述建议随 C-6 一并校订 |
| 4 | Android 首启「仅充电时处理」默认 true → 未统一，进 BACKLOG | **声明成立（矛盾仍在），但 BACKLOG 漏登记** | app_bootstrap.dart:56-57 vs PRODUCT.md:44「默认关」；BACKLOG.md 无此条 → C-2、C-5 |
| 5 | HUD 独立小窗 → PRODUCT 未写（CONTRIBUTING 有备注） | **成立（缺口仍在）** | PRODUCT.md 全文无 HUD；CONTRIBUTING.md:37-49 完整备注；hud_window_root.dart 存在 → C-3 |
| 6 | 托盘「立即生成今日总结」→ 文档未写（建议补一句） | **成立（缺口仍在）** | desktop_shell.dart:76、:145；PRODUCT.md:22 未列入口 → C-4 |

### 3.3 「文档内部矛盾」1 条

| # | 声明 | 结论 | 证据 |
|---|---|---|---|
| 1 | PRODUCT 旧版 51/55 行自相矛盾 → 已重写该段 | **成立** | 现 PRODUCT.md:54 为重写后的修复清单（13 项均已核实落码）；:58 如实保留「实时降噪仍未实现」——内部矛盾已消除。:58 尾注过期是新问题 → C-1 |

**复核小计：20 条声明中 17 条完全成立、3 条部分成立（均为「行为成立但留有残留/登记缺口」，无一条虚假声明）。**

---

## 四、PRODUCT.md 重点范围逐项核对（全部通过）

| PRODUCT 声明 | 代码证据 |
|---|---|
| 引导完成即监听；按上次意图恢复（主动停止过就不恢复） | onboarding_page.dart:39-47；app_bootstrap.dart:345-364（listening/recording→true、stopped→false、paused 不算停止） |
| Android 运行期对账补录、触发后处理 | app_bootstrap.dart:366-389（回到 listening 与 onResume 两时机 `repairer.repair()` + `processPending()`）；服务侧确实只写 WAV（android_task_handler.dart:116 `NoopRecordingRepository`） |
| 总结只在用户点击时发生、不存在定时自动生成 | app_bootstrap.dart:189-190；lib/services/ 无调度器文件 |
| 静音 3 分钟、防抖 0.5s、预录 5s、裁尾 10s、60 分钟切段、手动结束 | recorder_config.dart:9-13；auto_recorder.dart:9（finishSegment 同静音收尾口径） |
| 无 Key 时总结页引导卡 + 直达设置；判定失败按疑似保留不丢内容 | summary_page.dart:166-211（`llm-key-hint`、`go-llm-settings`，app_zh.arb:557-559）；app_bootstrap.dart:261-264（无 Key 抛错）；triage_service.dart:278-282（SummaryException → `_parkUndecided` 落 pending） |
| 判定失败自动重试最多 3 次、暂停后卡片给「重试」 | triage_service.dart:29（`maxAutoTriageAttempts = 3`）、:236-238（达上限跳过）、:322-328（上限附注）；clip_card.dart:268（`retry-triage`） |
| 历史日期可补生成 | summary_page.dart:107、:423 |
| 彻底删除二次确认 | sort_page.dart:214-239（`confirm-purge`，app_zh.arb:203-204「永久删除，无法恢复」）；重新生成确认 summary_page.dart:625-648 |
| 最近删除默认 30 天、可调 1–90 | app_settings.dart:20；settings_page.dart:546-559 |
| 保留策略 30/90 天、文字永久 | app_settings.dart:18-19；retention 清理链（app_bootstrap.dart:326-333） |
| 录完后降噪、降噪失败回退原始、转写分离用降噪版 | post_processor.dart:103-126 |
| 实时字幕：缺模型录制照常；实时阶段统一「说话人 1」 | recording_engine.dart:37、:51、:94-102（四文件齐全才装配）；live_transcriber.dart:145（`speaker: 1`） |
| 隐私流向图口径 | privacy_flow.dart:1 |
| 总结只收「肯定+已确认」；空态不调用模型 | daily_summary_service.dart:131（只取 confirmed）、:63-64（空态直接生成「今天没有录到对话」） |
| maxTokens 给足 | claude_summary_generator.dart:71 `defaultMaxTokens = 128000`（:74 拒绝时降级 8192） |
| 磁盘：开始监听与开新片段前检查；恢复续听需连续两次 | auto_recorder.dart:10、:154-159、:486-495；pipeline_orchestrator.dart:160 |
| 大模型默认端点 `https://api.example.com/v1` · `glm-4.7` | app_settings.dart:12-13（引导卡文案「地址与模型名已预填好」与之呼应） |
| FTS5 trigram ≥3 字、短词 LIKE | echo_data/src/db/search.dart:9、:29 |
| 搜索建议词 | app_zh.arb:620（含「合同、晋中、妙搭」） |
| 引导 3 步（隐私→授权→模型） | onboarding_page.dart:53、:55-89 |
| 启动补跑不阻塞界面 | pipeline_orchestrator.dart:53-58（异步补跑 + 注释记载 2026-10-16 真机事故缘由） |
| 反悔（移回待确认/改判不是正事） | clip_card.dart:287（`unconfirm-clip`）、:254/:293（含对已确认片段的 `reject`） |
| 实时字幕模型三档共用、约 198 MB、不参与档位完整性判定 | model_manifest.dart:211-238（四文件合计 198,271,793 字节）、:206-208、:251-254、:291（`liveAsrPresent`） |
| Android 前台服务 + WakeLock | android_recorder_proxy.dart:93（`allowWakeLock: true`） |

---

## 五、本轮新行为的文档缺口核对（派发范围 3）

| 新行为 | PRODUCT 现状 | 结论 |
|---|---|---|
| 设置页「总结行为」说明行（summary-on-click） | PRODUCT.md:22 已有「不存在定时自动生成」的承诺；说明行本身是 UI 呈现 | 无缺口（UI 细节按分工不进 PRODUCT，承诺层已覆盖） |
| 引导完成自动监听 | PRODUCT.md:36「首次引导完成后立即开始监听」 | 已写，一致 |
| Android 回前台对账补录 | PRODUCT.md:36「Android 运行期间由主 isolate 对账服务 isolate 写下的 WAV 并补录、触发后处理」 | 已写，一致（「回到 listening 与回前台」两个触发时机属实现细节，产品语义已覆盖） |
| HUD 独立小窗 | 未写（CONTRIBUTING.md:37-49 有） | **缺口仍在** → C-3（体检已建议，未补） |

---

## 六、留给总指挥的动作清单

1. 改 PRODUCT.md:58 验证状态尾注（C-1）——优先，一句话的事
2. 改 PRODUCT.md:44 平台默认值表述（C-2），顺带决定 BACKLOG 是否补登记（C-5）
3. PRODUCT 补 HUD 一句（C-3）、托盘总结入口半句（C-4）
4. 更新 AUDIT.md:150 §六-14 与 §五「过滤 chips」表述（C-6）
5. 代码侧（可选）：triage_service.dart:19-23 注释追平、清理或注释 summaryHour/summaryMinute 残留字段（C-8）
