# AGENTS.md — 今日回响 · 项目习惯引导

> 面向在本仓库干活的 AI agent：这里写项目的全貌和做事的习惯，不是逐步操作手册。具体怎么做由你判断，只要不出下面这条轨道。细节以三份文档为准：`docs/PRODUCT.md`（产品事实）、`docs/DESIGN.md`（视觉规范）、`docs/CONTRIBUTING.md`（开发约定）。

## 项目是什么

「今日回响」——全天自动录音、全程本机处理、按任务意义归置、点击才总结的声音日记。四条链路：录音（降噪→VAD→预录→实时转写）→ 处理（说话人分离→三分类判定）→ 总结（用户点击才发生）→ 留存（FTS5 检索、到期清理）。唯一用户是作者本人（非技术型中文用户）。隐私是红线：音频与转写全部本机完成，只有文字在用户点击总结时发给用户自己配置的大模型接口；检查更新只向 GitHub 发版本号与平台。

## 仓库地图

pub workspace，单 `pubspec.lock`：`apps/today_echo`（Android + macOS App：界面、后台录音服务、依赖装配）+ `packages/` 九包——core（领域模型与模块契约）、audio（采集/WAV）、speech（sherpa-onnx：VAD/降噪/转写/分离）、data（drift+SQLite，FTS5；LLM 供应商域配置存数据根 `config/llm.json`）、summary（双协议大模型总结+飞书）、update（GitHub 版本检查与安装包下载）、platform（macOS 原生）、logging（日志中心：Talker 唯一引擎、轮转文件 sink、跨 isolate 转发）、acceptance（端到端验收）。模块之间只经 echo_core 契约通信。职责分表见 CONTRIBUTING.md。

## 做事习惯

- **开发不落在 main 上**：新功能与修复在 git worktree 里开分支干（`git worktree add .worktrees/wt_<主题> -b feat|fix|restyle/<主题>`，`.worktrees/` 已 ignore），main 只收验收过的合并。能并行的任务各开一个 worktree、文件域不重叠。纯文档、单行级小修例外。worktree 放项目内是为了 IDEA MCP 能直接索引到（符号与主检出同名会双份，IDEA 级重构注意指对文件）。**合并进 main 后随手清理**：`git worktree remove` 删工作树目录、`git branch -d` 删已并分支，不留残骸。
- **提交小步、中文说清意图**：一个提交说清做了什么与为什么，提交历史是写给验收者看的。
- **交前自验**：`dart analyze` 零告警、`dart format .` 无 diff、受影响的包跑测试。运行器按包分：纯 Dart 包（echo_core、echo_summary、echo_update）`dart test`；其余（echo_data/echo_audio/echo_speech/echo_platform/echo_acceptance/apps）必须 `flutter test`。
- **测试跟着行为走**：公开类有测试；音频逻辑用 WAV 文件或合成采样做确定性验证。
- **文档跟代码走**：`docs/` 三文档描述已落地的事实，代码变了要追平；UI 信息不进 PRODUCT，产品行为不进 DESIGN。
- **能用子 agent 就分担**：`.zcode/agents/` 四个——worktree-dev（通用开发）、echo-qa（只验不改）、ui-polish（视觉对齐）、docs-sync（文档回写）。主 agent 管分工与验收。

## 基调与红线

- 视觉基调「shadcn 中性」（2026-12-03 拍板，shadcn-restyle 轮）：`shadcn_ui 0.61.2` + `material_ui ^1.11.1` 底座，页面控件一律 `Shad*` 或应用侧 `Echo*`；**无蓝**（zinc 中性），**唯一彩色是 destructive 红**（只给删除与错误），旧状态色与绿、橙全部退役，状态靠形状 / 层级 / 文字（实心点 = 录制、空心环 = 监听、条纹 = 处理中、描边 + 空心方块 = 待确认、`secondary` + 勾 = 已确认）。色值只从 `EchoTokens` token 取（页面不出现裸 `Color(0x…)`；`lib/ui` 仅 `echo_tokens.dart` 定义色值），数字一律 mono + tabular，无多色渐变。**玻璃只剩 HUD 原生层**：主窗无玻璃、无玻璃设置，固定表面不玻璃不投影；HUD 用原生 `NSVisualEffectView`（`.hudWindow` / `darkAqua` / 圆角 16）+ 透明窗，Flutter 内容层画 74% `background` 纱 + `inkBorder` 1px + 圆角 16。交互行为基准是 `docs/今日回响 产品设计原型/`（视觉语言已作废，只取行为），组件行为以 shadcn_ui 0.61.2 源码为准，冲突以 DESIGN.md §9.2 裁决记录为准。细节见 `docs/DESIGN.md`（shadcn 中性规范）。
- **Material 页面组件不引回**：apps/today_echo 无 `material.dart` import、不手写 Material 本地化委托、无 go_router；`material_ui` 只作 shadcn_ui / gpt_markdown 底座，App 代码仅在 3 个根壳（`app.dart`、`run_app.dart`、`hud_shad_app.dart`）与测试壳取 `ThemeMode`。gpt_markdown 是唯一例外（内部有 Material 控件），必须经 `EchoMarkdown`（`GptMarkdownTheme` + `GptMarkdown(style:)`，见 DESIGN.md §5.12）显式接线，否则落紫/蓝回落主题。
- l10n 只改 `.arb` 源文件（中英两份）；`app_localizations*.dart` 是生成物，不手改（改完跑 `flutter gen-l10n` 重建）。
- LLM 层是双协议（Anthropic Messages 兼容 + OpenAI 兼容 `/v1/chat/completions`）：baseUrl 记得带 `/v1`（`endpoint.dart` 的 buildEndpoint 会补）；maxTokens 给足（≥128000），thinking 块吃满预算会得到空 content。三类密钥（LLM key、远程 ASR key、飞书 App Secret）明文存数据根 `config/llm.json`，不再存 SQLite SecretStore。
- 模型文件、录音文件、生成目录不进库。

## 踩过的坑

- FittedBox 子级必须自然宽（定宽子级被恒定缩小）；行式条目左右分置用 `EchoListRow` 的 `title` / `trailing` 插槽，**不要用 Wrap + spaceBetween**——Wrap 的 spaceBetween 要求子级自然宽，子级一撑满宽就每次必折行（设置行、下载清单都踩过）。
- `ShadPopover` 的 `controller` 与 `visible` 是 XOR（库断言 `Either controller or visible must be provided`）：`EchoPopupMenu` 只传内部 controller；同一弹层不要再同时传 `visible`。
- `ShadSlider` 的 `initialValue` 与 `controller` 是 XOR（库断言 `(initialValue != null) ^ (controller != null)`）：片段详情用 `ShadSliderController(initialValue: 0)` 并只传 controller，不能两个都给。
- `ShadInput` 的 `initialValue` 与 `controller` 二选一（库断言 `Either initialValue or controller must be specified`）；本项目统一用 `TextEditingController`，由 State 持有并在卸载时 dispose。
- `ShadSelect` 的 `value` 为 null 时必须给 `placeholder`（库断言 `placeholder must not be null when value is null`），否则空选中态直接崩。
- `EchoSegmented` 视觉与命中分离：视觉项高 32、轨道 38，外层 44 命中带按水平位置映射到具体项；改分段尺寸时保住 44 命中，不要只缩视觉项。
- gpt_markdown 1.4.1 的 `GptMarkdownThemeData` **没有正文槽位**：标题/代码/链接/引用/表格/checkbox/alert 走 `GptMarkdownTheme`，正文基准样式必须另经 `GptMarkdown(style:)` 传入（`EchoMarkdown` 已封装）；只包主题会把正文落回 Material 默认样式。
- 页面测试走 `test/helpers.dart` 的 `pumpPage`（`ShadApp` 壳 + `EchoTextScale` + `AppViewScope`）；不要用裸 MaterialApp 包页面——生产是 `ShadApp` 树，Material 壳下的断言/时序行为与生产不符。
- **`flutter test` 必须在包目录内运行**：workspace 根跑 `flutter test` 会构建空资产束，依赖包资产/字体的用例会误红（2026-11-24 实测 today_page_test 从根跑红、从 `apps/today_echo` 跑全绿）。纯 Dart 包（echo_core、echo_summary、echo_update）仍是 `dart test`。
- 页面不 import `package:flutter/material.dart`、不用 Material 页面控件；gpt_markdown 是唯一 Material 底座使用者，必须经 `EchoMarkdown`（`GptMarkdownTheme` + `GptMarkdown(style:)`，DESIGN.md §5.12）接线，否则落紫/蓝回落主题。
- 桌面 840px 断点起双栏（`AppViewScope` / `EchoViewScope`）；textScaler 2.0、窄宽度不溢出是验收口径（应用级「文字大小」× 系统 2.0 最坏组合也要验）。
- window_manager 开不了第二个窗口（HUD 现走 desktop_multi_window 独立子窗，见 CONTRIBUTING「多窗口备注」）；setAsFrameless 不可逆。
- desktop_multi_window 子窗：create 返回 ≠ 子 engine 就绪（早期 channel 推送抛 CHANNEL_UNREGISTERED/NO_HANDLER，推送要尽力而为 + 就绪握手补快照）；反复 create/destroy 有句柄泄漏（上游 #484），HUD 用「一次创建 + show/hide 复用」。透明窗口必须清 `FlutterViewController.backgroundColor`（Flutter 3.7.0 起默认黑，只清窗口层会被烤成不透明黑）。别开 `isMovableByWindowBackground`——AppKit 原生拖动会在 pan 达 touch slop 前吞事件，松手 tap 误触「恢复主窗」，拖动走手势 → startDrag 通道 → performDrag。HUD 的唯一真玻璃是原生 `NSVisualEffectView` 垫层（`.hudWindow` / `darkAqua` / 圆角 16），Flutter 只画 74% `background` 纱 + `inkBorder` 1px + 圆角 16；内容 pane 是自绘 `DecoratedBox`，`GestureDetector` 需 `HitTestBehavior.opaque` 才能整窗起手拖动。
- AnimationController 会随状态反复建/拆的 State 必须用 TickerProviderStateMixin：Single 版一生只发一个 ticker（旧控制器 dispose 后也不重置），第二次建即抛 multiple tickers（HUD 呼吸点）。
- **日志已全量迁 Talker（2026-12）**：唯一入口 `EchoLog`（`packages/echo_logging`，echo_core re-export），内部 Talker 历史 + observer 写 `<数据根>/logs/app.log`（8MB 轮转）与控制台；Android 服务 isolate 写 `app.service.log` 并转发主 isolate；HUD 只转发。**每个 engine/isolate 的静态 sink 独立，必须显式 configure**；`Isolate.run` 一律用 `runLoggedIsolate`，`Isolate.spawn` 传 `IsolateLogChannel.sendPort`，否则 isolate 内日志静默。macOS `os.Logger`/unified logging/`NSLog`、Android `android.util.Log`、原生 `NativeLog` 文件写入全部退役，原生只经 `NativeLogBridge.write(level, tag, message)` 转发。等级设置存 `config/logging.json`，Flutter/原生/服务 isolate 统一跟随。

---
轨道就这一条：本机跑、shadcn 中性（无蓝、唯一彩色 destructive 红）、文字不出设备、main 只收验收过的合并。轨道之内，细节你定。
