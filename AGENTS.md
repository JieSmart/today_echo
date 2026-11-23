# AGENTS.md — 今日回响 · 项目习惯引导

> 面向在本仓库干活的 AI agent：这里写项目的全貌和做事的习惯，不是逐步操作手册。具体怎么做由你判断，只要不出下面这条轨道。细节以三份文档为准：`docs/PRODUCT.md`（产品事实）、`docs/DESIGN.md`（视觉规范）、`docs/CONTRIBUTING.md`（开发约定）。

## 项目是什么

「今日回响」——全天自动录音、全程本机处理、按任务意义归置、点击才总结的声音日记。四条链路：录音（降噪→VAD→预录→实时转写）→ 处理（说话人分离→三分类判定）→ 总结（用户点击才发生）→ 留存（FTS5 检索、到期清理）。唯一用户是作者本人（非技术型中文用户）。隐私是红线：音频与转写全部本机完成，只有文字在用户点击总结时发给用户自己配置的大模型接口。

## 仓库地图

pub workspace，单 `pubspec.lock`：`apps/today_echo`（Android + macOS App：界面、后台录音服务、依赖装配）+ `packages/` 七包——core（领域模型与模块契约）、audio（采集/WAV）、speech（sherpa-onnx：VAD/降噪/转写/分离）、data（drift+SQLite，FTS5；LLM 供应商域配置存数据根 `config/llm.json`）、summary（双协议大模型总结+飞书）、platform（macOS 原生）、acceptance（端到端验收）。模块之间只经 echo_core 契约通信。职责分表见 CONTRIBUTING.md。

## 做事习惯

- **开发不落在 main 上**：新功能与修复在 git worktree 里开分支干（`git worktree add .worktrees/wt_<主题> -b feat|fix|restyle/<主题>`，`.worktrees/` 已 ignore），main 只收验收过的合并。能并行的任务各开一个 worktree、文件域不重叠。纯文档、单行级小修例外。worktree 放项目内是为了 IDEA MCP 能直接索引到（符号与主检出同名会双份，IDEA 级重构注意指对文件）。**合并进 main 后随手清理**：`git worktree remove` 删工作树目录、`git branch -d` 删已并分支，不留残骸。
- **提交小步、中文说清意图**：一个提交说清做了什么与为什么，提交历史是写给验收者看的。
- **交前自验**：`dart analyze` 零告警、`dart format .` 无 diff、受影响的包跑测试。运行器按包分：纯 Dart 包（echo_core、echo_summary）`dart test`；其余（echo_data/echo_audio/echo_speech/echo_platform/echo_acceptance/apps）必须 `flutter test`。
- **测试跟着行为走**：公开类有测试；音频逻辑用 WAV 文件或合成采样做确定性验证。
- **文档跟代码走**：`docs/` 三文档描述已落地的事实，代码变了要追平；UI 信息不进 PRODUCT，产品行为不进 DESIGN。
- **能用子 agent 就分担**：`.zcode/agents/` 四个——worktree-dev（通用开发）、echo-qa（只验不改）、ui-polish（视觉对齐）、docs-sync（文档回写）。主 agent 管分工与验收。

## 基调与红线

- 视觉基调「灯下誊写」：安静纸感，描边块 + 行式列表 + 留白，不用 Material 默认设计语言；颜色是状态不是装饰（琥珀 = 录制与主动、青瓷 = 监听/确认），无绿色系（青瓷是唯一豁免）、无多色渐变，色值只从 EchoColors token 取。交互基准是 `docs/今日回响 产品设计原型/`，冲突以 DESIGN.md §7.5 裁决台账为准。
- l10n 只改 `.arb` 源文件（中英两份）；`app_localizations*.dart` 是生成物，不手改。
- LLM 层是双协议（Anthropic Messages 兼容 + OpenAI 兼容 `/v1/chat/completions`）：baseUrl 记得带 `/v1`（`endpoint.dart` 的 buildEndpoint 会补）；maxTokens 给足（≥128000），thinking 块吃满预算会得到空 content。三类密钥（LLM key、远程 ASR key、飞书 App Secret）明文存数据根 `config/llm.json`，不再存 SQLite SecretStore。
- 模型文件、录音文件、生成目录不进库。

## 踩过的坑

- FittedBox 子级必须自然宽（定宽子级被恒定缩小）；行式条目左右分置用 `SplitRow`（`ui/widgets/split_row.dart`）不用 Wrap——Wrap 的 spaceBetween 要求子级自然宽，子级一撑满宽就每次必折行（设置行、下载清单都踩过）。
- InkWell 需要 Material 祖先，没有就点击静默失效。
- 桌面 840px 断点起双栏；textScaler 2.0、窄宽度不溢出是验收口径。
- window_manager 开不了第二个窗口（HUD 现走 desktop_multi_window 独立子窗，见 CONTRIBUTING「多窗口备注」）；setAsFrameless 不可逆。
- desktop_multi_window 子窗：create 返回 ≠ 子 engine 就绪（早期 channel 推送抛 CHANNEL_UNREGISTERED/NO_HANDLER，推送要尽力而为 + 就绪握手补快照）；反复 create/destroy 有句柄泄漏（上游 #484），HUD 用「一次创建 + show/hide 复用」。透明窗口必须清 `FlutterViewController.backgroundColor`（Flutter 3.7.0 起默认黑，只清窗口层会被烤成不透明黑）；别开 `isMovableByWindowBackground`——AppKit 原生拖动会在 pan 达 touch slop 前吞事件，松手 tap 误触「恢复主窗」，拖动走手势 → startDrag 通道 → performDrag。
- AnimationController 会随状态反复建/拆的 State 必须用 TickerProviderStateMixin：Single 版一生只发一个 ticker（旧控制器 dispose 后也不重置），第二次建即抛 multiple tickers。

---
轨道就这一条：本机跑、安静纸感、文字不出设备、main 只收验收过的合并。轨道之内，细节你定。
