# 开发约定

## 仓库结构（pub workspace）

| 目录 | 职责 | 依赖 |
|---|---|---|
| `packages/echo_logging` | 日志中心（纯 Dart）：Talker 封装（`EchoLog` 六级 + `trace/traceSync`、`EchoTag` 标签、2000 条历史）、8MB 轮转文件 sink 与控制台、跨 isolate/engine 转发（`runLoggedIsolate` / `IsolateLogChannel`）、日志尾部读取（崩溃报告用） | 仅 talker |
| `packages/echo_core` | 领域模型、模块契约（`lib/src/contracts`，含实时字幕端口 `LiveTranscriber`、周总结仓储 `WeeklySummaryRepository`）、平台无关业务逻辑：录音状态机、后处理流水线、总结调度（日总结 `DailySummaryService` + 并列的周总结 `WeeklySummaryService`）、连续记录天数纯函数（`recorder/streak.dart`） | 纯 Dart |
| `packages/echo_audio` | 麦克风采集（record）、WAV 文件输入源、WAV 写盘（wav_io） | echo_core |
| `packages/echo_speech` | sherpa-onnx：Silero VAD、四档转写（低 Paraformer small / 中 SenseVoice / 高 Qwen3-ASR 0.6B / max Qwen3-ASR 1.7B，高与 max 支持术语表热词与繁转简；转写与声纹前做电平归一化，见下方「语音链路备注」）、实时字幕（本机档按目录型号装配——zipformer / paraformer 流式型号走 `SherpaLiveTranscriber`、伪流式 `offline-pseudo` 走 `PseudoLiveTranscriber` 复用当前档离线识别模型，远程流式档 `RemoteLiveTranscriber`；装配分派见下方「实时字幕备注」）、远程 ASR 转写（`RemoteTranscriber`，multipart 上传 WAV 到 `{baseUrl}/v1/asr`，失败由上层回退本机模型；`ChunkedRemoteTranscriber` 按本机 VAD 语音段切段逐段上传，按段起点还原句级时间戳）、说话人分离（pyannote-3.0 / max 档 reverb-diarization-v2 分段 + CAMPPlus/ERes2NetV2 声纹 + 声纹质心复校验与相邻段合并，见「语音链路备注」）、降噪（GTCRN，max 档 DPDFNet8，按档位选型）、模型清单与下载（GitHub / hf-mirror / ModelScope，可续传；档位下载清单 `manifestFor` 按磁盘现状标注，与 `install` 首快照共用构造，Demo 仿实现同口径） | echo_core |
| `packages/echo_data` | drift + SQLite：录音、文字稿（FTS5 trigram 检索）、日总结、周总结（独立表 `weekly_summaries`，schema v4）、设置；全部常规配置存 `app_config` 键值表（密钥已迁出，见「配置存储」）；LLM 供应商域配置存数据根 `config/llm.json`（`LlmConfigRepository`，原子写、损坏回落空配置）；磁盘清理 | echo_core |
| `packages/echo_summary` | 大模型总结与任务意义判定（双协议：Anthropic Messages 兼容（Claude 协议）与 OpenAI 兼容（`/v1/chat/completions`，Bearer 单头），SSE 流式请求与事件流解析，见下方「大模型请求备注」；baseUrl 归一与 key 打码共用 `llm/endpoint.dart`；模型列表拉取与连接测试在 `llm/model_catalog.dart`）、飞书云文档 + 消息（只发文字） | echo_core |
| `packages/echo_update` | 版本检查与安装包下载（纯 Dart）：GitHub Releases API（匿名请求、User-Agent 带版本、403 限流映射为可读错误）、SemVer 比较（pub_semver；稳定版只收稳定版、预发布可收预发布）、按平台/ABI 匹配资产（`-android-arm64.apk` / `-android-universal.apk` / `-macos.dmg`）；流式下载器（进度、取消、HTTP Range 续传、302 跟随） | echo_core |
| `packages/echo_platform` | 原生插件：macOS 阻止系统空闲休眠（IOPMAssertion）、开机自启（SMAppService）、安全作用域 bookmark 创建/解析（`saveSecurityBookmark` / `resolveSecurityBookmark`，macOS 沙盒下用户自选目录的持久访问权，见「数据存储位置备注」） | echo_core |
| `packages/echo_acceptance` | 端到端验收测试：真实组件（VAD/降噪/转写/分离/drift/总结生成器）拼成流水线，以 WAV 文件喂入自动验证产品需求 | echo_audio、echo_core、echo_data、echo_speech、echo_summary |
| `apps/today_echo` | Android + macOS App：界面（`shadcn_ui 0.61.2`；`material_ui` 只作底座与 `ThemeMode`）、后台录音服务、依赖装配（实时字幕行在 Android 侧经 isolate 协议转发，见下方备注） | 以上全部 |

模块之间只通过 `echo_core` 的契约通信，不互相依赖实现。

### 配置存储

配置分两处：**常规配置**统一走 `ConfigStore`（drift 的 `app_config` 表，键名见 `ConfigKeys`）：设置表单
仍是 `settings` 表的单行 JSON，模型档位、实时字幕型号（`ConfigKeys.liveAsrModel`，模型页「实时字幕模型」目录的选用标记）、监听与首启标记也都是这张表里的普通键。旧的 `<modelsRoot>/tier.txt`、
`<dataRoot>/state.json`、`.first_launch_done` 与系统钥匙串条目由 app 层的
`LegacyConfigImporter` 在启动装配时一次性迁移并清理（迁移完成后写
`flags.configMigrated=true`，不再触碰旧载体）。新增配置一律用 `ConfigKeys` 常量，
不再引入新的小文件或系统安全存储依赖（两个例外：数据根指针 `data-root.json`——
它是装配期引导信息而非应用配置，必须放在数据根之外才能在被换掉后仍可读，
见下方「数据存储位置备注」；以及 UI 外观偏好 `config/ui_prefs.json`——只存「文字大小」（`textScale`），
由 UI 层 `UiPrefsService` 读写，原子写、缺失/损坏回落默认；旧版 `glass` 键
忽略读取、下次写入自然丢弃，语义与 `ConfigStore` 无重叠，见 DESIGN.md §5.10）。设置表单（`AppSettings`）含远程转写字段：
`asrRemoteEnabled`（默认关）、`asrBaseUrl`（默认空，由用户自行填入）与
`liveAsrSource`（录制中实时字幕的识别来源 `local` / `remote`，默认 `local`，
未知值按 `local` 口径处理）；设置表单另有
`streakReminderEnabled`（当晚无录音提醒开关，默认 `true`；`fromJson` 对
非 bool 值按默认 `true` 兜底）。

**密钥存 `config/llm.json`（2026-11 LLM 供应商域起，不再存 SQLite）**：大模型
API Key、远程 ASR key、飞书 App Secret 三类密钥连同供应商域配置（供应商列表 +
总结 / 判定指派）明文存数据根 `config/llm.json`（`packages/echo_data/lib/src/repositories/llm_config_repository.dart`，
原子写：先写 `.tmp` 再 rename；文件缺失 / JSON 损坏一律回落空配置，不阻断启动；
`watch()` 流回推供 UI 即配即消）。迁移是**两段式**：

1. **库内段（drift schema v5）**：`echo_database.dart` 的 `onUpgrade` 把
   `app_config` 里 `secret.` 前缀的三键（原 `SecretKeys.llmApiKey` /
   `SecretKeys.asrApiKey` / `SecretKeys.feishuAppSecret`，库内键
   `secret.llm.api_key` 等）原样搬进 `migrated_secrets` 中转表再删原键——三条
   语句包显式事务 + `INSERT OR IGNORE`（进程在搬完 / 删完之间崩溃时重跑幂等）；
   写 JSON 文件不放进表迁移（文件 IO 依赖 `EchoPaths`，失败应可重试，与「表迁移
   必须一次成功」的失败语义纠缠）。
2. **落盘段（app 装配层）**：启动时 `app_bootstrap.dart` 的 `carryOverSecrets`
   经 `SecretCarryover`（`packages/echo_data/lib/src/secrets/secret_carryover.dart`）
   读出中转表三键 → 写入 llm.json（旧 llmApiKey 非空才构造 id 固定 `migrated`
   的「已有配置」迁移供应商并指派给总结与判定——无 key 的空壳供应商不建；
   asr / 飞书密钥写 llm.json 根字段）→ 落盘成功后清空中转表（失败不清，下次
   启动重试）。

`SqliteSecretStore`（`secret.` 前缀键值）**仅剩历史迁移读取用途**：新密钥一律
写 llm.json（设置页的飞书 App Secret 也经 `LlmConfigRepository` 写根字段，不再
写 SecretStore——否则改动永远不生效）；远程 ASR key 的读取在 `tiered_speech.dart`
优先走 llm.json 根字段、为空才回落旧 SecretStore（迁移完成前的历史装配 / 测试
注入）。中转表里的值同样是明文密钥，读出即清、不落日志。

### 连续记录天数 / 周总结 / 失败文案净化约定（2026-11-09）

- **连续记录天数纯函数**（`packages/echo_core/lib/src/recorder/streak.dart`，经
  `echo_core.dart` 导出）：某天有录音即算（`RecordingRepository.recordedDaysOfMonth`
  按月 SQL 聚合，只看 `startedAt`）；`recordingStreakDays` 吃「已记录天集合」纯计算，
  今天没录不重置、从昨天起算；`computeRecordingStreak` 是仓储版——**跨月必须逐月
  并批**，且月初没录时链起点「昨天」落在上个月，起始月取「昨天所在月」（不仅取
  当月），一次确定后不再随数据变化；循环直到链最早日不顶到已取最早月的 1 号，
  或取满 **24 个月**防呆上限。改动这段注意别把 `recordedDaysOfMonth` 换成拉全表。
  UI 侧 `streakDaysProvider` 是按 `DateTime(today)` 的 `FutureProvider.autoDispose.family`，
  N=0 由 `_StreakLine` 自行收敛为 `SizedBox.shrink()`（DESIGN.md §5.5）。
- **当晚无录音提醒调度**（`apps/today_echo/lib/services/streak_reminder_scheduler.dart`）：
  时间经 `package:clock` 的 `clock.now()` 取（fake_async 可驱动），每日本地 21:30
  （`streakReminderHour/Minute`）；链式 `Timer` 重排用 `nextStreakCheckAfter`（与
  已删除的自动总结 `SummaryScheduler.nextRunAfter` 同口径）。**启动补查口径**：仅当
  今天 21:30 已过才 `await _check()` 一次，21:30 前启动只排定时器、不立即打扰。
  到点判定走 `shouldRemindStreak`（设置开 + 今天 0 段才 true），通知里的 N 用
  `computeRecordingStreak` 从昨天起算的值。装配层在 `app_bootstrap.dart` 创建，
  **没有 BuildContext**：按 `settings.followSystemLocale` / `settings.languageTag` 解析
  locale 后直接 `lookupAppLocalizations(locale())` 取 `streakReminderTitle` /
  `streakReminderBody`（与 App.materialApp 的 locale 口径一致），通知复用现有
  `FlutterLocalNotifier`（macOS + Android 同一条装配路径），失败只经 `onError` 记日志、
  不抛给用户。这条通知**不调用模型、不出文字**。
- **周总结「本周回响」架构**（`WeeklySummaryService` 在 `echo_core`，仓储实现在
  `packages/echo_data/lib/src/repositories/weekly_summary_repository.dart`）：与
  `DailySummaryService` **并列、不实现 `SummaryController` 契约**（该契约是 UI 日总结
  与托盘「总结今天」的入口，避免把 `UnsupportedError` 塞进日总结服务）；UI 走独立
  provider `weeklySummaryGenerateProvider`（函数形态，便于 demo/测试注入）与
  `weeklySummaryRepositoryProvider`（`StreamProvider` 观察 `watchWeekStart`），装配层
  与 `demo.dart` 各自 override。输入是本周（周一到周日）各天的 `DailySummary.markdown`
  ——一天一段 `SummaryInputSegment`，**不是片段行**；本周无任何日总结时直接生成占位
  markdown、不调用模型。落盘 `<dataDir>/summaries/weekly-YYYY-MM-DD.md`（周一日期，
  `formatDayLabel`）、入库 `weekly_summaries`（`week_start` 主键，`insertOnConflictUpdate`
  覆盖同周），飞书推送沿用 `settings.feishuEnabled` + `DynamicSummaryPublisher`、失败
  不阻断本地保存，系统通知经 `Notifier`。`weekStartOf` / `weekStartKey` 都把任意一天
  归一到周一，调用方传周中某天不会「同一周查不到」。**无定时自动生成**：代码里没有
  周总结 Timer/Scheduler，只有用户在总结页点击 `_generateWeek` 才触发（产品红线）。
  DB 变更：schemaVersion 升到 **4**，`onUpgrade` 用 `from < 4 && to >= 4` 建
  `weeklySummaries` 表（drift `onUpgrade` 只调一次，`from` 是打开前版本，`from < N`
  保证 v1→vN 顺序走完），`echo_database.g.dart` 是生成物。
- **失败文案净化**（`apps/today_echo/lib/services/summary_error_sanitizer.dart`）：
  纯函数 `sanitizeSummaryError(String raw)`，**错误页与日总结失败通知共用同一净化**——
  `summary_page.dart` 的 `userFacingError` 直接委托它（日总结与周总结的错误行都走），
  `services/summary_assembly.dart` 的 `NotifyingSummaryController.generateNow` 失败通知
  body 也走它（周总结 `WeeklySummaryService` 不经该 wrapper、失败不上屏通知，只在
  总结页错误行净化）。规则：已加技术前缀的 `SummaryException` 系列剥前缀与「（原因：…）」
  尾巴留人话；HTML/DOCTYPE/网关状态码（504/502/gateway timeout/bad gateway）/超长
  （>200 字）归一为「总结服务暂时不可用（网络或网关超时），请稍后重试」；其余保留
  原文但截断 80 字附在「生成失败，请稍后重试」后；空串给「生成失败，请稍后重试」。
  新增异常类型时把前缀加进 `_exceptionPrefixes`，别在 UI 或通知里另写一套格式化。

## 规则

- 每个 Dart 文件顶部用 `///` + `library;` 写明本文件职责。
- 优先使用成熟开源库，不重复造轮子。
- 每个公开类都要有测试；音频相关逻辑用 WAV 文件或合成采样做确定性测试。
- 根目录执行：`flutter pub get`、`dart analyze`（零告警）、`dart format .`、各包跑测试。**测试运行器按包分（2026-11 复核）**：纯 Dart 包 `dart test`——只有 **echo_core、echo_summary 与 echo_update** 三个（pubspec 无 flutter 依赖、测试只 import `package:test`）；其余包一律 `flutter test`——echo_data / echo_audio / echo_speech / echo_platform / echo_acceptance / apps/today_echo（这些包的测试 import `package:flutter_test`，`dart test` 编译失败：`dart:ui` 不可用）。**运行目录也固定（2026-11-24 实测）**：flutter 系包测试必须在**包目录内**运行——workspace 根跑 `flutter test` 会构建空资产束，依赖包资产/字体的用例会误红（today_page_test 从根跑红、从 `apps/today_echo` 跑全绿）；纯 Dart 包 `dart test` 不受影响。
- **新功能开发与问题修复一律在 git worktree 里进行**（详见根目录 `AGENTS.md` 的标准流程）：`git worktree add ../today_echo_wt_<主题> -b feat|fix|restyle/<主题>`；主仓 main 只做验收合并与 WIP 清理。子 agent 完成后在 worktree 分支 commit，不自行合并回 main，由主 agent 统一验收（merge → 全量验证）；合并后删除 worktree 与已合并分支。只改自己负责的目录；需要改 `echo_core` 契约时在汇报里说明，由主分支统一合并。例外：纯文档改动、单行级 trivial 修正可直接在 main 上做。
- 根 `pubspec.lock` 由主分支合并时重新生成，合并冲突时以 `flutter pub get` 结果为准。
- 本机工具链（2026-12-03 复核）：**Flutter 必须 ≥3.47.0**（shadcn_ui 0.61.2 的 SDK 下限；gpt_markdown 1.4.1 要求 ≥3.44，取两者较高值；本机实测 Flutter 3.50.1 / Dart 3.14）。stable `Flutter` 在 PATH（version-fox 管理）即可完成全部本地开发与 macOS 构建——仓库已不依赖 windowing 实验特性（见「多窗口备注」）；`Xcode.app` 与 CocoaPods 已安装。nativeapi 补丁已 vendor 进仓库 `third_party/nativeapi`（见「CI 与发版」），不再依赖 `~/development/patches/nativeapi` 本机目录。`pub get` / `analyze` / `test` / `build macos` 均可本机直接执行。
- 不提交模型文件、录音文件和生成目录。
- 项目文档在 `docs/`：PRODUCT.md（产品事实）、DESIGN.md（视觉设计）、CONTRIBUTING.md（本文件，开发约定）；面向 AI agent 的流程铁律与陷阱清单在根目录 `AGENTS.md`，常用子 agent 定义在 `.zcode/agents/`。

### UI 测试与视觉纪律（shadcn 中性，2026-12-03）

- **UI 依赖与边界**：`shadcn_ui ^0.61.2` 是页面控件唯一来源；`material_ui ^1.11.1` 只作底座（lock 实际 1.12.0），App 代码只在 3 个根壳（`lib/ui/app.dart`、`lib/run_app.dart`、`lib/ui/hud/hud_shad_app.dart`）与测试壳取 `ThemeMode`，页面不 import Material 控件；`gpt_markdown ^1.4.1` 渲染总结；`lucide_icons_flutter ^3.1.25` 单轨图标。历史：旧 UI 体系已移除，不得引回。
- **页面测试一律走 `test/helpers.dart` 的 `pumpPage` 壳**：包装 `ShadApp`（theme=`EchoShadTheme.light()`、darkTheme=`EchoShadTheme.dark()`、delegates 只有 `AppLocalizations.delegate`（ShadApp 自动追加 Global* 委托）、builder 内 `EchoTextScale` + `AppViewScope` 840 断点）；`themeMode` 收 `material_ui.ThemeMode`。**不要用裸 MaterialApp 包页面**——生产是 `ShadApp` 树，Material 壳下的断言/时序行为与生产不符。
- **textScaler 测试口径**：`EchoTextScale` 在 textScale==null 时读 `platformDispatcher.textScaleFactor`（**不读继承的 MediaQuery**，并用 `MediaQuery.copyWith(textScaler: TextScaler.linear(factor))` 覆盖外层）——外层包 MediaQuery textScaler 是假绿，用例必须设 `tester.platformDispatcher.textScaleFactorTestValue = 2.0`（addTearDown 复位）；系统 2.0 输入 → 实际渲染 1.6（钳制）。应用级「文字大小」档位 × 系统 2.0 的最坏组合单独覆盖。
- **明暗各跑一遍**：gpt_markdown 显式接线、对话框 / 菜单 / dock 等明暗相关用例用 `themeMode: ThemeMode.dark` 各跑一次。
- **视觉纪律**（DESIGN.md §2.4 / §8）：无蓝；唯一彩色是 destructive 红（删除与错误）；旧状态色、绿、橙退役；状态靠形状 / 层级 / 文字，不靠颜色单独区分；**断言里不许出现库默认绿 / 橙 / 蓝**；页面取色不出现裸 `Color(0x…)`（只走 `EchoTokens` / 组件主题）；所有会变的数字 mono + tabular；HUD 唯一玻璃是原生 `NSVisualEffectView`。
- **gpt_markdown 接线**：必须走 `lib/ui/widgets/echo_markdown.dart` 的 `EchoMarkdown`（`GptMarkdownTheme` 接标题/代码/链接/引用/表格/checkbox/alert，正文基准样式另经 `GptMarkdown(style:)` 传入）；1.4.1 的 `GptMarkdownThemeData` 没有正文槽位，只包主题会落回 Material 默认紫/蓝。
- **finders**：Material 特有 finder（`find.byType(Switch)` 等）不可用，改 `find.byType(EchoSwitch)` / `find.byType(ShadButton)` 或 Key；「无 Material Dialog」回归断言 `find.byType(Dialog) findsNothing` 保留在弹窗测试里。
- **应用图标生成**：`apps/today_echo/tool/gen_icons.py`（cwd `apps/today_echo`，需 Pillow）生成 macOS `AppIcon.appiconset` 与 Android `mipmap-*`；底 `#1C1B18` + 纸白声纹 `#F1EEE8`，4 倍超采样。改图标设计重跑脚本生成全套，不手改单张 PNG。

### 数据存储位置（macOS）备注 —— `feat/storage-path`

- **数据根指针 `data-root.json`**（echo_data 的 `DataRootPointer`）：固定放在
  application support 目录（数据根之外），内容 `{"path", "bookmark"}`；读取一律
  容错——文件缺失、JSON 损坏、path 为空、指向目录已不存在都返回 null（视为
  「使用默认位置」），绝不让坏指针阻断启动。写入是**原子的**（先写同目录
  `.tmp` 再 rename，断电不再截断正文件）。`app_bootstrap` 的数据根解析优先级：
  测试注入 override > 指针 > 默认 `EchoPaths.resolve()`（macOS 默认根是家目录
  `~/.today_echo`，Android 仍是 application support + `AppIdentity.dataDirName`）。
- **macOS 沙盒授权**：选目录走 `file_selector`（apps/today_echo 新依赖，
  NSOpenPanel / powerbox），`Release.entitlements` 加
  `com.apple.security.files.user-selected.read-write`（Debug 构建不沙箱，无需此
  entitlement）；持久访问权经 echo_platform 的 `saveSecurityBookmark` /
  `resolveSecurityBookmark` 通道存进指针的 bookmark 字段，启动时先解析 bookmark
  恢复访问权，失败降级为路径直读。
- **迁移前预检在 service 层**（`StorageLocationService.preflight`，UI 不重复实现），
  八项全过才迁移：路径关系、目标形态（真实目录）、目标为空、目标可写、源数据
  根存在、源数据可读、源数据库有效、目标卷剩余空间。要点：
  - 路径关系按**真实路径**比较（`_canonicalizeSync`：最深已存在祖先
    `resolveSymbolicLinksSync` 后拼回剩余段；macOS 大小写不敏感卷与 `/var` 等
    符号链接祖先都由此折回真实形态；解析失败降级词法比较）。与当前根相同 /
    包含它 / 在它内部一律拒绝（内部目标会让复制自嵌套直到写爆磁盘）；同一
    会话内最近一次写入指针的目录也纳入同样三关系把关（防「数据根套数据根」）。
  - 路径关系失败与目标形态失败（普通文件 / 符号链接）都会**短路**，探针文件
    绝不落到被拒目标及其父目录。
  - 目标已存在必须是空目录（根级 `db/` 豁免——迁移自身快照前会建它，豁免与
    复制排除 db 同口径；macOS 系统元数据如 `.DS_Store` 也豁免——Finder 打开
    过文件夹就会自动生成，不算内容，体积对账两侧同步忽略）；`switchOnly` 准入另加绝对路径与可写性（目标不存在
    探最近已存在祖先），否则指针写进只读 / 系统目录会让下次启动直接失败。
  - 空间检查带 10s 超时（df 在挂死卷上永不返回），查不到 / 超时按「不确定」
    通过（可写已验证且复制中途失败不破坏旧数据）；migrate 停录音后对目标卷
    做空间二次复核，堵预检与迁移之间的时间窗。
- **迁移失败语义**：指针只在快照、复制与校验全部成功后写；失败（快照 / 复制 /
  校验 / 写指针）指针未写、旧数据绝不删，重启后仍用原位置。复制跑在后台
  isolate（1 MB 块读写、每 4 MB 上报进度），迁移前先停录音。
- **迁移期间不关数据库**：drift 的 `close()` 在流查询清理处会活锁——watch 流
  存在暂停态监听器时（如列表页滚走），`QueryStream.close()` 等暂停监听器交付
  done 事件，而暂停的监听器永不恢复投递，close 实测永不返回（2026-10-28 真机
  迁移卡死实证）。改用 SQLite `VACUUM INTO` 对打开中的库做一致性快照到新位置
  （含 WAL 内容、单文件；主连接照常服务，应用全程可用），复制则排除根级 db
  目录，db 校验只验 SQLite 文件头（快照产物是整理过的单文件，体积与源天然
  不同）。切换后重启生效，重启前旧库照常服务。

### 日志约定（Talker 唯一引擎）

- **唯一入口是 `EchoLog`**（`packages/echo_logging`，`echo_core` re-export）：`verbose/debug/info/warning/error/critical` 六级 + `trace/traceSync`（函数进出/耗时/异常一条龙）；旧 `echoLog/echoLogError` 只作 info/error 兼容壳，新代码不用。生产代码禁止裸 `print` / `debugPrint`（`echo_logging` 内部例外）。
- **Talker 是唯一引擎**：`EchoLog` 内部由 Talker 收集（历史 2000 条），observer 统一写文件与控制台。**不再使用任何系统日志工具**：macOS `os.Logger`/unified logging/`NSLog`、Android `android.util.Log`、原生 `NativeLog` 文件写入全部退役；原生只保留 `NativeLogBridge` 转发（`NativeLogBridge.write(level, tag, message)`，0 verbose … 5 critical）。
- **文件**：主进程 `<数据根>/logs/app.log`（8MB 轮转保留 1 份 `.1`）；Android 前台服务 isolate `<数据根>/logs/app.service.log`；HUD 子引擎日志经 HUD 通道转主引擎写 `app.log`。旧 `native.log` 只读兼容，崩溃归档放在 `logs/legacy/`。
- **等级**：设置页「日志」分组可调（详细/调试/信息/警告/错误/关闭），Flutter 与原生统一跟随；debug 构建默认 `debug` + 控制台开，release 默认 `info` + 控制台关；设置存 `config/logging.json`，即时生效并下发原生/服务 isolate。
- **跨 isolate/engine**：每个 isolate/engine 的 `EchoLog` 独立，必须显式 configure；`Isolate.run` 用 `runLoggedIsolate`（`echo_logging`），`Isolate.spawn` 传 `IsolateLogChannel.sendPort` 并在入口 `EchoLog.configureForwarder`；Android 服务 isolate 写自己的 `app.service.log` 并同时向主 isolate 转发；HUD 只转发不写文件。
- **标签**：`EchoTag` 常量（启动/录音/语音/判定/总结/留存/数据/配置/平台/窗口/更新/HUD/诊断/后台错误/原生），不再“定死十一个”，新链路可扩但优先复用。
- **埋点密度**：每个 service/manager 的公开方法至少 1 条 `trace`（热方法改聚合）；每次状态迁移 1 条 debug（from→to、原因、关键 id）；每个外部边界 begin/success/failure 各 1 条；每个 `catch` 1 条 error；生命周期 init/dispose/start/stop/pause/resume 各 1 条 info；页面进入/离开与关键 CTA 1 条。
- **隐私红线**：不打 API Key / token / webhook 凭据（配置写入时密钥键打码为 `***（长度 N）`）；不打转写与总结正文，只打长度/句数/标题；baseUrl 只打 scheme + host（走 `echoLogOrigin`，不落路径与 query）；本地路径只保留 basename 或替换为 `<本地路径>`。
- **高频流绝不逐条打**：电平、VAD 帧、实时字幕逐句/逐 partial、HUD 10Hz 推送、下载 chunk、仓储逐条 CRUD 都不打；只在片段/文件/分钟/批次边界聚合。
- **崩溃 AI 归因**：`CrashExplanationService` 在启动发现待展示崩溃时自动调用用户配置的大模型（总结指派 → 判定指派 → 第一个启用且齐备供应商），只发脱敏后的错误/堆栈尾部/最近日志尾部（总 ≤16k，本地路径替换），输出四段大白话（结论/依据/影响/你可以，≤300 字）；设置可关，弹窗内明示。提示词与裁剪在 `crash_explanation_prompt.dart`（`crashPromptVersion`），日志/堆栈视为不可信数据、防注入。

### 语音链路备注（录音增益、电平归一化与高 / max 档识别）

- **录音链路只有一个增益所有者（B 组收口，2026-12）**：`AutoRecorder` 用 raw 帧喂 Silero VAD，并在 `AdaptiveLevelNormalizer`（`echo_core/lib/src/recorder/level_normalizer.dart`）里用同一份 raw 算 RMS / 自适应底噪 / SNR，输出 `conditioned = clamp(raw * gain)`；监听 / 预录阶段只借它的人声回退与底噪估计参与触发判定，不采用放大采样，预录环形缓冲保存 raw；进入 recording 后才把 conditioned 用于 WAV 写盘、实时字幕与远程字幕 push。VAD 永远不吃放大帧；电平显示仍用 raw 峰值。人声判定 = `silero(raw) || (snr ≥ 8 dB && 非稳态 && rms ≥ 最低有效电平)`；底噪只慢速跟随非语音帧且上升限速；约 1 秒能量历史 `std/mean < 0.12` 连续约 60 帧判稳态噪声（不累计语音、增益快速回 1）；目标 −22 dBFS、最大 +24 dB、单次连续放大不超过约 3 秒。会话开始全量 reset；开段与片段关闭都复位增益与语音估计、保留底噪（触发后的下一帧从 1 倍起放大）。参数都在 `RecorderConfig`（`autoGain` / `vadEnergyFallback` 可回退旧行为）。**下游 `LiveTranscriber.push` / `LiveSegmenter.push` 的契约是「接收已条件化 PCM」，实现方不得再挂 normalizer**（原 `StreamingLevelNormalizer` 已删除）。
- **正式转写远程优先（`feat/remote-asr`）**：app 层 `TieredSpeechEngines` 装配的 `Transcriber` 在本机档位模型之前先尝试远程 ASR——`asrRemoteEnabled` 开且 `asrBaseUrl` 非空才走；可选 key 读 `config/llm.json` 根字段 `asrApiKey`（v5 迁移后密钥只住 llm.json，为空回落旧 SecretStore，见「配置存储」；服务端鉴权由部署方决定）。echo_speech 的 `RemoteTranscriber` 把降噪后的 WAV multipart 上传到 `{baseUrl}/v1/asr`，任何失败（文件缺失 / 网络 / 非 200 / 响应体不合约定）抛 `RemoteAsrException`，调用方记日志后回退本机四档，不阻塞后处理。app 层经 `ChunkedRemoteTranscriber` 包装：与本地转写同用「电平归一化 + Silero VAD」把整段切成语音片段后逐段上传，按段起点还原多句带真实时间的 Utterance——整片直传会拼出一条覆盖全片的句子，说话人按最大时间重叠塌缩成整段一人（2026-10-28 远程上线后暴露）；分段准备失败（VAD 模型缺失、非 16 kHz）退回整片直传保持旧行为，任一段上传失败整体抛 `RemoteAsrException` 走本机回退。只影响录音结束后的正式转写：说话人分离始终本机；录制中实时字幕有独立的本地/远程档位（见「实时字幕（录制中流式转写）备注」），不受该开关影响。

- **降噪会压低电平**：GTCRN 对 16 kHz 输入整体衰减明显（实测同一段录音 RMS 0.0098 → 0.0039、0.0275 → 0.0063，约 −8 ~ −13 dB），而降噪版是说话人分离与回放的输入（转写改回原始音频，见「多路转写备注」）。
- **转写/声纹前必须归一化**：`TieredTranscriber._transcribeSync` 与 `SherpaDiarizer._diarizeSync` 在切段 / 提取声纹前调用 `normalizeLevel`（`lib/src/asr/level_normalizer.dart`：按 20 ms 帧能量估底噪、取明显高于底噪的帧的中位数当典型语音响度，把它拉到 0.08（约 −22 dBFS）；增益上限 30 dB、只放大不衰减、孤立爆音靠逐样本削顶处理）。**不要改回按绝对峰值取增益**——实测降噪后文件的峰值比典型语音高 12–23 dB，一个爆音就能把增益锁死、整段仍轻十几 dB。实测同一段录音，未归一化时最高档输出大量错字短句（`检组。/幸福的。/我是谁？`），归一化后恢复为语义通顺的长句，VAD 语音覆盖率 60.5% → 72.5%。新增任何「读 WAV → 识别/声纹」的入口都要走这一步，否则会重演最高档识别劣化。
- **识别结果要容错解析**：`getResult` 在模型输出含裸换行时会抛 `FormatException`（sherpa 拼 JSON 未转义），一段失败会让整个片段的转写清零（2026-10-20 实录两段）。`tiered_transcriber.dart` 的 `_resultText` 在解析失败时用 `result_text.dart` 从异常携带的原始 JSON 里抢救 `text`，取不到才 rethrow。
- **Qwen3-ASR 的解码预算不要调大 `maxTotalLen`**：decoder 的 KV 缓存按该值静态分配（28 层 × K/V，int8 decoder 本身 756 MB），512 是内存红线；`maxNewTokens` 已设为 512（与 `maxTotalLen` 匹配），实测 128/512/1024 在真实录音上输出逐字相同，传递上限不是准确率瓶颈。高档 0.6B 与 max 档 1.7B 共用同一配置构造（`qwen3AsrModelConfig`，仅目录不同）；max 档 decoder int8 约 1.9 GB（清单实测），内存红线只会更紧。
- **max 档清单与下载源实测口径（`feat/max-tier`）**：`model_manifest.dart` 的体积与 sha256 为实测——max 档 2026-11、其余档 2026-10，上游更新模型时需同步。max 档组成：Qwen3-ASR 1.7B 官方导出（`asr/qwen3-asr-1.7b/`，识别模型约 2.4 GB、全套约 2.6 GB）+ DPDFNet8 降噪 + reverb-diarization-v2 int8 分段；VAD 与声纹（ERes2NetV2）沿用高档文件；tokenizer 三件套与高档 0.6B 同源同 sha256，但两档目录各自落盘（各档安装自洽）。自动推荐只有中低两档（`recommendTier`）——高档与 max 体积大、速度慢，只作为用户主动选择的升级。
- **ModelScope 源注意事项**：`DownloadSource.modelScope`（魔搭，单文件直链 302 到 CDN，DioModelDownloader 自动跟随重定向）。Qwen3-ASR 1.7B 官方导出**只有 ModelScope 提供单文件**（仓库 `zengshuishui/Qwen3-ASR-onnx`），无 GitHub / hf-mirror 镜像——这类唯一源文件在 `ModelFile.urlFor` 里对任何来源都返回 ModelScope 地址（回落即返回它）；换源重试靠「产出同一 URL 的来源跳过」去重，避免白打一遍请求。连通性探测文件按源区分：campplus 在 ModelScope 无镜像，该源用 max 档 Qwen3-1.7B 的 tokenizer 小文件探测（`kModelScopeProbeFile`，约 12 KB）。
- **降噪器按档位选型（`feat/max-tier`）**：`GtcrnDenoiser` 更名 `SherpaDenoiser`，模型与 sherpa 配置类由 `SpeechModelPaths.denoiserKind` 决定——max 档 DPDFNet8（`OfflineSpeechDenoiserDpdfNetModelConfig`），其余档 GTCRN；分块降噪链路不变。DPDFNet8 对电平的影响尚未实测，`normalizeLevel` 的「只放大不衰减」兜底保留（压得少则增益自然落在 1.0 附近），实测后在 `sherpa_denoiser.dart` 文件头注释校准结论。
- **说话人声纹复校验（`feat/max-tier`）**：`SherpaDiarizer` 在聚类后对时长 ≥0.6s 的段从归一化采样里切片提嵌入、与各说话人质心做余弦复判——「确实不像自己」（ownSim < threshold）且「更像别人」（bestSim − ownSim > margin）才改判；一轮内按轮首质心同步决定、统一应用，最多 2 轮、零改判提前停；短段（< 0.6s）与空嵌入不参与改判也不参与质心。参数都挂在 `SherpaDiarizer` 构造参数上（`reverifyMinSegmentSeconds` 0.6 / `reverifyMargin` 0.10 / `reverifyThreshold` 0.30 / `reverifyMaxRounds` 2），纯逻辑在 `speaker_reverify.dart`（不依赖原生库，可独立测试）；复校验后 `mergeAdjacentTurns` 合并相邻同说话人段（首尾相接才合并，跨静音间隙不合并）。改判只动说话人归属，不增删句子。

### 单片段重转写备注 —— `feat/retranscribe-button`

- **入口与语义**：`PostProcessor.retranscribe(recordingId)`（echo_core）对单个已完成片段重跑转写 + 说话人分离并整篇覆盖旧文字稿；转写器是装配时注入的同一个 `Transcriber`（`TieredSpeechEngines` 动态解析，每次调用重读档位 / 远程 ASR 设置 / 高档热词），所以重转写用的就是「当前」设置。降噪版缺失时先补一次降噪、失败回退原始版（只记日志，不标失败）。不动 triage / title / triageNote，也不触发重新判定。
- **失败语义与流水线相反，别「顺手统一」**：流水线失败把片段标 `failed`（卡片会切错误页）；重转写失败保持 `completed` 与旧文字稿、异常原样 rethrow 给调用方。`_transcribeAndAssign` / `_saveTranscript` 是两条路径的公共主体，落库与错误处理由调用方各自写——合并回去就会重演「失败吃掉旧文字稿」。
- **与流水线共用 `_busy` 防重入**：忙碌时抛 `StateError`（「后处理进行中，请稍后再试」），不是静默空操作（与 `runNow` / `processPending` 的语义不同）；进度照常经 `progress` 流汇报。音频双空（rawPath 空且无降噪版）抛「音频文件已被清理」。
- **落稿前必须重读片段**（`RecordingRepository.byId`）：转写耗数秒，期间归置动作不经 `_busy` 直写仓库，若用开始时的旧快照收尾，会把 triage 写回原值、甚至复活已彻底删除的片段。重读为 null = 已删除：静默丢弃结果（不 save 文字稿、不 upsert、不抛错）；还在则用新快照收尾 upsert。
- **UI 装配三件套**（`apps/today_echo/lib/ui/providers/providers.dart`）：`retranscribeProvider`（装配层必须 override——bootstrap 注入 `processor.retranscribe`，`DemoBackend(retranscribe:)` 注入测试 fake，默认模拟 600ms 成功）、`retranscribeClipProvider`（成功后 invalidate `transcriptProvider` 刷新该卡文字稿缓存；`StateError` 剥 `Bad state:` 前缀转纯中文 `RetranscribeException`）、`clipRetranscribeStateProvider`（每卡 running / error 状态表：成功即清条目，失败保留错误文案直到重试，start 覆盖旧错误）。

### 多路转写备注 —— `feat/asr-multipass-merge`

- **为什么不是「重跑三遍」**：sherpa 离线识别是确定性的，同一条路径重跑必然得到同一文本，没有信息增益；多路必须来自**不同的输入音频或切分方式**（原始 vs 降噪、VAD 切分 vs 整段分块）。
- **三路**（`TieredTranscriber implements MultiPassTranscriber`）：A `raw+vad`、B `raw+chunk`（块长 = `maxSpeechDuration`）、C `denoised+vad`；时长 > 300 s 只跑 A/B；识别模型只加载一次三路共用。降噪版缺失、读取失败，或降噪失败后调用方把原始路径当降噪路径传进来（两路径相同）时，C 路自动省略。
- **合并**（`echo_core/lib/src/pipeline/transcript_merge.dart`）：按结束时间做加权区间调度，最大化总字数，重叠超过较短句 50% 的两句互斥；平局先比句数（保住 VAD 路的句级边界）、再比覆盖时长。任一单路的句子天然互不重叠，因此合并必然 ≥ 最优单路——这条不变量有单测把守，改算法时别丢掉它。合并只处理文本与时间，说话人由 `assignSpeakers` 重新归属，不从任何一路搬运。
- **输入路径拆分**：转写一律 `rawPath`，分离优先降噪版；原始音频被保留策略清理（只剩降噪版）时回落单路、用降噪版转写，并在日志里说明。
- **契约兼容**：`Transcriber` 接口不动，新增 `MultiPassTranscriber`；远程 ASR / 测试假件只实现单路时 `_transcribeAndAssign` 自动回落。

### 实时字幕（录制中流式转写）备注

- 链路：`AutoRecorder`（echo_core）持有 `LiveTranscriber`（契约在 `contracts/audio.dart`），只喂**已成功写盘**的帧（含预录，字幕与落盘内容一致），行流转发到 `RecorderController.liveTranscript`；新片段开始 reset、片段结束补发空表清屏。来源按 `AppSettings.liveAsrSource` 二选一，remote 档是 `RemoteLiveTranscriber`（见下一条）；local 档（默认）按 `ConfigKeys.liveAsrModel` 选用的实时字幕型号分派——**实时字幕的装配点是 `buildRecordingEngine`（`apps/today_echo/lib/services/recording_engine.dart`），不是 tiered_speech.dart**（后者只管后处理离线转写 / 降噪 / 分离的档位动态解析）。
- 端点规则（`feat/live-caption-upgrade`，2026-11-17）：`SherpaLiveTranscriber` 的端点三值在 `live_transcriber.dart` 顶部提取为 `kEndpointRule1SilenceSeconds` / `kEndpointRule2SilenceSeconds` / `kEndpointRule3UtteranceSeconds` 并**显式钉住**（sherpa-onnx 侧默认全 0.0，只开 `enableEndpoint` 会「出字但永不切分」——看起来像成功；`live_transcriber_test` 断言非 0）。rule1 保持 2.4s（无语音容忍，sherpa 标准）；rule2 / rule3 取**同传档 0.8s / 8s**（由听写档 1.2 / 20 改，实时字幕更快出字；正式转写不受影响——录后整段转写兜底）。改值必须同步测试。
- 逐字口径：只有真流式型号（zipformer / paraformer）有逐字上屏的 partial 行（每次文本变化经 `lines` 发出）；伪流式（`offline-pseudo`）只有定稿行、说完一句出一句。HUD 与「今天」页时间线的 partial 行用亮色 + 打字光标（`BlinkingCaret`，`ui/widgets/blinking_caret.dart`，两处共用；「减少动态效果」时静止常亮，测试 pumpAndSettle 依赖它），已定稿行用次级色。
- HUD 滚动（`feat/live-caption-upgrade`，2026-11-17）：HUD 字幕区为滚动多行（`live_hud.dart`；窗口 270×270，`MainFlutterWindow.swift` 的 `hudContentSize`）——贴底自动滚到最新行，用户上滚离开底部 `kHudStickBottomPx`（24px）后暂停跟随、回底恢复；`_scroll` listener 维护 stick 状态，内容签名（行数 + 末尾行文本 + partial 标记）变化时 post-frame `jumpTo(maxScrollExtent)`。
- 装配分派与伪流式（`feat/max-tier`）：分派抽成可测的 `resolveLiveTranscriber`（同文件）——伪流式选项（`offline-pseudo`，`LiveAsrEngine.pseudo`）构造 `PseudoLiveTranscriber`，透传已装档位的 `SpeechModelPaths` 与术语表（档位未装降级纯录制）；常规型号维持 `SherpaLiveTranscriber.forOption`（文件齐全才装配）；未知 id、文件不齐、构造失败一律返回 null 纯录制，不阻塞录音。`PseudoLiveTranscriber` 与 `SherpaLiveTranscriber` 实现同一 `LiveTranscriber` 契约、可互换：push 缓冲**已由 AutoRecorder 条件化**的采样并经 Silero VAD 断句（`LiveSegmenter`，超长段强制切，此处不再二次归一化），语音段结束后送**常驻**识别 isolate 的 OfflineRecognizer（只构造一次、跨段不解绑——Qwen3 模型加载数秒，不能每段重载），识别配置与离线转写共用 `recognizerModelConfig` 全档分派、文本后处理同 `postProcessText`（低档补标点、高 / max 繁转简）；lines 契约为「当前片段全部行」，伪流式只有定稿行（说完一句出一句）、partial 恒空；单段识别失败只记日志丢段，reset 后旧片段的在途结果按代数丢弃。术语表透传给识别 isolate，在 Qwen3 系模型上作热词。
- 远程流式档（`RemoteLiveTranscriber`，`feat/ws-live-asr`）：接收已条件化的 float PCM（不再归一化），转 16-bit LE PCM、攒约 160ms 一包，经 WebSocket 推到由 `asrBaseUrl` 推导的 `wss(s)://主机/v1/asr/ws?lang=…`（https→wss、http→ws、无 scheme 按 https；llm.json 根字段 `asrApiKey` 非空时带 Bearer 头，服务端鉴权由部署方决定）。服务端是 Qwen3-ASR 伪流式（每轮把当前窗口整段重编码，LocalAgreement-2 连续两轮一致才出稿）：帧为 `{"type":"partial"|"final","committed":"…","pending":"…"}`——committed 只增不改、按句末标点切 final 行，pending 每次整段替换、作末尾一条 partial 行。断线按退避重连（1s 起、15s 封顶），重连成功把整个会话缓冲（上限 64MB、超限丢最旧）从头重发让服务端按新波形重算，显示侧按已确认字数去重续接。契约要求 `push` 永不抛错：连接失败只让实时字幕空缺，绝不影响录音。`reset`（新片段）先同步把当前文本定稿为 final 行，再异步收口：旧连接发 `flush`、限时 3s 等 `final`、补上的尾部字并入 final 行重发一次、最后发空表并关闭——一条连接一条波形，片段边界即连接边界。稳定出字晚 1~2 秒属服务端正常行为；remote 档不检查本地实时字幕模型，`asrBaseUrl` 为空时回落本机档。
- 模型清单：实时字幕模型不随档位内置（`kTierFiles` 不含 liveAsr 文件），目录 `kLiveAsrOptions` 四项、用户在模型页自选，选用标记存 `ConfigKeys.liveAsrModel`——可下载型号 `zipformer-xlarge`（约 771 MB）/ `zipformer-large`（约 160 MB）/ `paraformer`（约 237 MB）的文件路径互不重叠、可在盘上共存（`liveAsrFilesPresent` 按清单字节数粗判），外加免下载的伪流式 `offline-pseudo`：文件清单为空，installed / present 恒真，`liveAsrDirFor` 对它显式抛错防误用（无独立模型目录，调用方直接用档位 `SpeechModelPaths`）；对伪流式 install 只写选用标记、不触发下载，remove 只清选用。删除的型号若是选用中的，选用标记连带清掉（`_clearLiveAsrSelection` 比对后清除）。
- 装配时机：`buildRecordingEngine` 装配时各查一次——local 档型号文件不齐则静默纯录制、不报错，remote 档直接挂 `RemoteLiveTranscriber`（地址为空回落本机档）；`liveAsrTier` / `liveAsrGlossary` 是装配新增参数，bootstrap 桌面与 Android 两条链路都透传（Android 配置跨 isolate 只传基础类型：档位以 name 传、服务侧 `tierFromName` 解析，术语表传字符串列表）。装配结果固化到引擎生命周期：监听中改选 / 补全的实时字幕型号要重开监听（`startListening` 必经 `rebuildEngine`）才生效；改 `liveAsrSource` / 服务地址等设置项由设置监听即时触发引擎重建（监听中会收尾当前片段再以新配置继续；桌面 `rebuildEngine` / Android `reconfigure` 同口径）。
- 跨 isolate：Android 前台服务 isolate 的实时字幕行经 `recorder_status_codec.dart` 的 `encodeLiveUtterances` / `decodeLiveUtterances` 以 `{'evt': 'live', 'lines': [...]}` 转发到主 isolate；该文件是录音状态与实时转写行跨 isolate 协议的唯一编解码处（纯函数，可独立测试）。

### 大模型请求（SSE 流式）备注 —— `fix/summary-sse-stream`、LLM 供应商域（2026-11）

- **总结与判定请求一律 SSE 流式**（`stream: true`，2026-10-21 落地）：网关（openresty 等）对非流式上游响应常有 60 秒级的 `proxy_read_timeout`，思考型模型生成全天总结常超该时限，整包等待会被 504 掐断（真机实录：非流式 3 次重试全败，同网关同模型流式 177 秒正常完成）。dio 5 的 `receiveTimeout` 语义是相邻数据块的间隔，增量事件持续到达会不断重置，不会误报超时。
- **双协议**（2026-11 供应商域起）：Anthropic Messages 兼容（Claude 协议）与 OpenAI 兼容（`/v1/chat/completions`，鉴权只用 `Authorization: Bearer` 单头、system 提示词放 `messages[0]`）各有一套总结生成器与判定器（`claude_summary_generator.dart` / `openai_compatible_client.dart` 等），按供应商的 `LlmProtocol` 分派（app 层 `summary_assembly.dart` 的 `generatorFor` / `judgeFor`）。baseUrl 归一逻辑两协议共用：`llm/endpoint.dart` 的 `buildEndpoint`（尾部斜杠忽略、未带 `/v1` 自动补齐）；`sk-` 形态 key 的错误文案打码 `maskKeyLike` 也在这份文件里（端点回显 key 的错误 message 落 UI / 日志前盖住）。
- **事件流解析集中在 `claude_sse.dart`**：整包收完后统一解析（正文量级几十 KB，无需增量消费）；`text_delta` 拼正文、`thinking_delta` 忽略、`error` 事件按类型映射。端点不支持流式退回普通 JSON 时走原有解析路径（`looksLikeClaudeSse` 判别），向后兼容（OpenAI 兼容侧同构：`openai_sse.dart` 的 `looksLikeOpenAiSse`）。
- **可重试判定是公开 API**：`SummaryRetriableException`（总结与判定共用）——限流 / 5xx / overloaded / 空内容（thinking 吃满预算）可重试，鉴权类不重试；不要改回私有异常。
- **模型列表拉取与连接测试**（`llm/model_catalog.dart` 的 `LlmModelCatalog`，实现 echo_core 契约 `ModelListFetcher` / `ConnectionTester`）：`GET /v1/models` 按协议选鉴权头（Anthropic `x-api-key` + `anthropic-version`、OpenAI 兼容 Bearer）；连接测试发最小请求（max_tokens 8、单条 user「ping」、非流式）。失败统一抛 `LlmConnectionException`（人话 message 带 statusCode），超时 30 秒。

### 版本检查（GitHub Releases）备注 —— 应用内更新（2026-11）

- **端点**：`GET https://api.github.com/repos/JieSmart/today_echo/releases?per_page=20`（`packages/echo_update/lib/src/github_release_checker.dart`，测试可注入 `releasesUri`）。请求头必须带 `Accept: application/vnd.github+json`、`X-GitHub-Api-Version: 2022-11-28`、`User-Agent: today_echo/<当前版本>`（GitHub 拒绝无 UA 请求）。匿名限流 60 次/小时/IP：403 + `x-ratelimit-remaining: 0` 映射为「请求过于频繁」。
- **版本规则**：tag 去 `v` 前缀后按 `pub_semver` 比较；跳过 draft 与无法解析的 tag；**当前版本含预发布标签时允许收预发布更新，否则只选稳定版**，在候选中取 SemVer 最高者（不看发布时间）。构建号 `+N` 不参与比较。
- **资产命名**：`today_echo-<版本>-android-arm64.apk`、`today_echo-<版本>-android-universal.apk`、`today_echo-<版本>-macos.dmg`（两个 release 工作流一致）。**Android split APK 的 versionCode 带 ABI 偏移**（arm64 = 2000+base），更新器必须按设备 ABI 选包（`device_info_plus` 的 `supportedAbis` 首项），跨类型覆盖会被系统判降级（`INSTALL_FAILED_VERSION_DOWNGRADE`）；arm64 包缺失才回落 universal。
- **安装链**：app 层 `lib/platform/update_installer.dart`——Android 下载到 `cacheDir/updates/`（FileProvider `cache-path updates/`），经 app 通道 `installApk` 交给系统安装器；安装前 `canInstallPackages` 检查 API 26+ 的「安装未知应用」授权，未授权时跳 `ACTION_MANAGE_UNKNOWN_APP_SOURCES`。macOS 下载到应用支持目录 `updates/`，`/usr/bin/open` 打开 dmg，不能自动替换 /Applications（沙盒 + ad-hoc 签名）。
- **状态**：`lib/services/update_controller.dart`（Riverpod Notifier，`idle/checking/upToDate/available/downloading/ready/failed`）只在内存，不写 `AppSettings`，避免每次检查触发全局设置流重建。启动静默检查在 `AdaptiveScaffold` 首帧后触发，失败只 log；发现新版本弹 info Banner，点击直达设置「关于」。
- **测试**：`echo_update` 用 `dart test`（`MockClient` + `_DioHttpClient` 适配断言请求头；本地 `HttpServer` 覆盖 302 / Range 续传 / 取消）；app 侧 `DemoBackend` 固定注入 fake checker/downloader/installer（返回「已是最新」），**不得让页面测试触网**。

### 多窗口（desktop_multi_window）备注 —— `feat/hud-multiwindow`（2026-11-09）

HUD 独立小窗使用 `desktop_multi_window`（MixinNetwork，hosted 0.3.1）：每个子窗是
**同进程里的独立 Flutter engine**，重跑 `main.dart` 按窗口参数分流。此前（2026-10-15
至 2026-11-08）走 Flutter 官方实验性 windowing API 的独立构建轨道已整体拆除：仓库
回到 stable 模板壳（`MainFlutterWindow.swift` + xib 主窗声明），全部本地开发与 CI
只依赖 stable SDK。

- **macOS 壳（模板形态）**：主窗 = 模板 `MainFlutterWindow`（frameAutosaveName 记忆
  1024×700 / 最小 520×480）；子窗由 desktop_multi_window 原生建（`CustomWindow`，
  初始 titled 800×600），`MainFlutterWindow.awakeFromNib` 里
  `FlutterMultiWindowPlugin.setOnWindowCreatedCallback` 为每个子 engine 注册插件
  （RegisterGeneratedPlugins——不注册则子窗内全部插件 MissingPluginException）并
  一次配齐 HUD 样式。
- **HUD 窗口样式（原生回调，一次到位）**：`styleMask = .borderless`（去系统边框）、
  `isOpaque = false` + `backgroundColor = .clear`（窗口透明）、
  **`controller.backgroundColor = .clear`（关键！）**、`hasShadow = false`、
  `level = .floating`（置顶）、`collectionBehavior = canJoinAllSpaces +
  fullScreenAuxiliary`（全屏应用之上可见）、`setContentSize` **270×270**、默认摆主屏
  右上角。**唯一玻璃是原生层**：窗口 `appearance = darkAqua`，Flutter view 下垫
  `NSVisualEffectView`（`blendingMode = .behindWindow`、`material = .hudWindow`、
  `state = .active`、圆角 16、`masksToBounds`）；Flutter 只画内容层
  `background` 74% + `inkBorder` 1px + 圆角 16（与原生玻璃一致，避免四角露条），
  永远暗色、文字固定 1.0（DESIGN.md §5.11）。**透明窗口的根因**：Flutter 3.7.0 起
  `FlutterViewController.backgroundColor` 默认黑色，只清窗口层压不住（scene 透明像素
  被烤成不透明黑）——`macos_window_utils` 同款处理；窗口层三件套
  （isOpaque/backgroundColor/层背景色）均需为 clear（`controller.view.layer` 亦显式
  清一次）。真机已验证：截图 alpha 检查四角全透（`screencapture -l` 的 PNG
  alpha 与真实窗口一致，方法可靠）。
- **整窗拖动**：LiveHud pan 起手 → 窗口私有通道 `today_echo/hud_window`
  `startDrag` → Swift 在主线程取 `NSApp.currentEvent` 执行 `performDrag`（window_manager
  startDragging 同款手法；platform channel handler 天然在主线程，无需旧 FFI 的
  performSelectorOnMainThread 派发）。**不开 `isMovableByWindowBackground`**：AppKit
  原生拖动会在 Flutter pan 达到 touch slop 前接管并吞掉移动事件，松手合成的
  tap 会误触 HUD 上的按钮（结束本段 / 打开主窗口）——与手势竞技场语义（§4.2.1）冲突
  （2026-11-11 起本体不再挂「恢复主窗」tap，恢复只走右下按钮）。
- **状态桥（无共享 Riverpod）**：子 engine 没有主 app 装配；主窗侧
  `HudWindowKeeper`（装配层持有）订阅录音引擎 status/levels/liveTranscript 三条流，
  经窗口专属 method channel 推送（协议与编解码见 `ui/hud/hud_window_protocol.dart`，
  StandardMethodCodec 原生类型，DateTime/Duration 转 ms 整数）；HUD 侧
  `HudWindowBridge` 喂本地流并实现 `RecorderController` 契约，经 ProviderScope
  overrides 替换 `recorderControllerProvider`——LiveHud / LiveWaveform 零改动复用
  （组件只依赖契约 provider，电平/转写/状态 provider 全部从它派生）。HUD 命令
  （结束本段/打开主窗口）回传主窗 handler。
- **生命周期：一次创建、show/hide 复用**：desktop_multi_window 反复创建/销毁子窗
  有句柄泄漏（MixinNetwork/flutter-plugins#484），show/hide 不销毁窗口。首次进入
  监听 `WindowController.create(hiddenAtLaunch: true)` → show；stopped 隐藏。注意
  **create 返回 ≠ 子 engine 就绪**：早期推送会抛 CHANNEL_UNREGISTERED / NO_HANDLER
  ——推送一律尽力而为（`_tryPush`），HUD 就绪握手（`hud/ready`）后主窗补推全量
  快照兜底。
- **已知限制**：透明子窗的 Dart 侧 setTransparentColor 不工作是上游开放 bug
  （#458）——本方案在原生回调改 NSWindow 绕过，不依赖该 API；子窗 engine 注册的是
  全量插件（window_manager 等注册无副作用，只要不在子 engine 里调用其窗口方法）。
  主窗关闭拦截回到 window_manager 路径（HideOnCloseWindowKeeper 隐藏驻留托盘）。

### 桌面外壳（desktop_shell.dart）

- **托盘菜单必须显式设触发模式**：tray_manager 0.8 底层 nativeapi 的托盘图标默认
  `ContextMenuTrigger = None`——菜单挂上（setContextMenu）也不会弹，必须 init 时
  `setContextMenuTrigger(clicked)`（左键单击弹出）。trigger 是图标层属性，后续
  setIcon / setContextMenu 不重置，设一次即可。
- **关窗 = 隐藏 + 藏 Dock（驻留）**：`HideOnCloseWindowKeeper` 拦截关闭后
  `windowManager.hide()` + `Application.setDockIconVisible(false)`（vendored
  nativeapi 的 NSApp.setActivationPolicy(.accessory)——窗口隐藏、Dock 与 Cmd+Tab
  消失、进程继续监听）；AppDelegate 的 `applicationShouldTerminateAfterLastWindowClosed`
  返回 false 兜底（拦截链路意外失效时进程也不随末窗终止，常驻 app 只走托盘「退出」）。
  「打开主窗口」统一走 `showMainWindow()`（先恢复 Dock 再调窗），托盘与 HUD
  「恢复主窗」共用；app 直接依赖 vendored nativeapi（apps pubspec 有 path 声明）。
- **入口分流**：`main.dart` 里 `WindowController.fromCurrentEngine()` 读窗口参数，
  `hud:<变体名>` = HUD 子窗（`runHudSubApp`），空参数 = 主窗；Android 用
  `Platform.isMacOS` 门控（desktop_multi_window 无 Android 实现）。注：主色调变体
  已随 2026-11-23 拍板 3 退役，参数恒为 `hud:lamp`，HUD 端固定暗色 `HudShadApp`、
  不再消费变体流；通道与协议保留（不动窗口机制），去留评估见 BACKLOG（环 12 P3）。

### CI 与发版（Gitea Actions）

- **发版流程**：改 `apps/today_echo/pubspec.yaml` 的 `version`（形如 `0.1.0+1`，`+` 后是 build 号，进 Android 的 versionCode）→ 提交 → 打 `v*` tag（如 `v0.1.0`）推送 → Gitea Actions（`.gitea/workflows/release.yml`）自动构建 Android APK 与 macOS zip，创建 Release 并上传产物（`today_echo-<版本>-android.apk` / `today_echo-<版本>-macos.zip`）。tag 与 pubspec 版本（`+` 前部分）不一致时工作流直接失败——先改版本提交，再打 tag。
- **构建演练**：`ci/debug` 分支推送或手动触发（`workflow_dispatch`）只构建不发布，末步打印产物 sha256 与体积清单；工作流验证通过后删除该分支。
- **runner 是自托管 macOS host 模式**（label `macos`），构建机是本机（`<build-host>`，launchd 常驻 `com.jiedev.gitea-runner`，配置在 `~/.gitea-runner/`；2026-11-25 从局域网另一台 Mac 迁来，旧 runner `macos-main` 已在 Gitea 侧禁用）。构建机约定：Android SDK 在 `$HOME/AndroidSdk`（JDK 由 flutter config 的 jdk-dir 指定）；**Flutter 路径由工作流「解析 Flutter 路径」步按候选探测**（`$HOME/.vfox/sdks/flutter` → vfox cache 兜底 → PATH 中的 flutter），命中即用、全无则明确报错退出——2026-11-24 run 24 因 flutter_main 缺失（构建机 SDK 被挪动）失败后加的兜底，构建机装哪种 Flutter 都能跑（仓库已无 windowing 依赖、stable/main 均可构建）；CocoaPods 在 `/opt/homebrew/bin/pod`。host 模式 runner 由 launchd 拉起、不继承登录 shell 的 PATH，工作流因此：每个步骤把 `/opt/homebrew/bin` 前置进 PATH、flutter 统一经 `$FLUTTER_BIN` 调用、不使用任何 JS 动作（`actions/*` 需要 node，launchd 默认 PATH 里没有）——改工作流时保持这些约束，yaml 里不出现绝对用户名路径。
- **Android release 签名**：CI 构建时由 Gitea secrets 现场生成——`ANDROID_KEYSTORE_B64`（keystore 文件的 base64）解码到 `android/app/upload-keystore.jks`，`ANDROID_KEYSTORE_PASSWORD` / `ANDROID_KEY_ALIAS` / `ANDROID_KEY_PASSWORD` 写入 `android/key.properties`（接线在 `android/app/build.gradle.kts`）。本地没有 `android/key.properties` 时 release 回落 debug 签名，开发零配置照常构建；签名材料不进仓库（根 `.gitignore` 与 `android/.gitignore` 双重忽略）。
- **nativeapi vendor**：`third_party/nativeapi` 是上游 0.5.2 的本地补丁版（MIT，差异只有 `runNativeApp` 改为运行时抛错并清掉死代码——Flutter app 不调用它）。vendor 原因：上游 0.5.2 在 main-channel SDK（Dart 3.15+）编不过（依赖已被移除的快照 isolate API），0.5.3 起仍未修；根 pubspec.yaml 的 `dependency_overrides` 将其固定为 path 源，stable 与 main-channel 轨道同源。上游发布兼容版后删掉 override 与该目录，切回 hosted。
- **macOS 包是 ad-hoc 签名**（无开发者证书与公证）：首次打开被 Gatekeeper 拦截时，在终端执行 `xattr -cr /Applications/today_echo.app` 后再打开（Release 说明已写明）。产物 app 实名 `today_echo.app`（`macos/Runner/Configs/AppInfo.xcconfig` 的 `PRODUCT_NAME`）。
