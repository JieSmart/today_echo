# 开发约定

## 仓库结构（pub workspace）

| 目录 | 职责 | 依赖 |
|---|---|---|
| `packages/echo_core` | 领域模型、模块契约（`lib/src/contracts`）、平台无关业务逻辑：录音状态机、后处理流水线、总结调度 | 纯 Dart |
| `packages/echo_audio` | 麦克风采集（record）、WAV 文件输入源、WAV 写盘（wav_io） | echo_core |
| `packages/echo_speech` | sherpa-onnx：Silero VAD、三档转写（SenseVoice / Paraformer small / Qwen3-ASR 0.6B）、说话人分离（pyannote 分段 + CAMPPlus/eres2netv2 声纹）、GTCRN 降噪、模型清单与下载（GitHub / hf-mirror，可续传） | echo_core |
| `packages/echo_data` | drift + SQLite：录音、文字稿（FTS5 trigram 检索）、总结、设置；密钥走 flutter_secure_storage；磁盘清理 | echo_core |
| `packages/echo_summary` | 大模型总结（Claude 协议 / Anthropic Messages API 兼容）、飞书云文档 + 消息（只发文字） | echo_core |
| `packages/echo_platform` | 原生插件：macOS 阻止系统空闲休眠（IOPMAssertion）、开机自启（SMAppService） | echo_core |
| `packages/echo_acceptance` | 端到端验收测试：真实组件（VAD/降噪/转写/分离/drift/总结生成器）拼成流水线，以 WAV 文件喂入自动验证产品需求 | echo_audio、echo_core、echo_data、echo_speech、echo_summary |
| `apps/today_echo` | Android + macOS App：界面、后台录音服务、依赖装配 | 以上全部 |

模块之间只通过 `echo_core` 的契约通信，不互相依赖实现。

## 规则

- 每个 Dart 文件顶部用 `///` + `library;` 写明本文件职责。
- 优先使用成熟开源库，不重复造轮子。
- 每个公开类都要有测试；音频相关逻辑用 WAV 文件或合成采样做确定性测试。
- 根目录执行：`flutter pub get`、`dart analyze`（零告警）、`dart format .`、各包 `flutter test` / `dart test`。
- **新功能开发与问题修复一律在 git worktree 里进行**（详见根目录 `AGENTS.md` 的标准流程）：`git worktree add ../today_echo_wt_<主题> -b feat|fix|restyle/<主题>`；主仓 main 只做验收合并与 WIP 清理。子 agent 完成后在 worktree 分支 commit，不自行合并回 main，由主 agent 统一验收（merge → 全量验证）；合并后删除 worktree 与已合并分支。只改自己负责的目录；需要改 `echo_core` 契约时在汇报里说明，由主分支统一合并。例外：纯文档改动、单行级 trivial 修正可直接在 main 上做。
- 根 `pubspec.lock` 由主分支合并时重新生成，合并冲突时以 `flutter pub get` 结果为准。
- 不提交模型文件、录音文件和生成目录。
- 项目文档在 `docs/`：PRODUCT.md（产品事实）、DESIGN.md（视觉设计）、CONTRIBUTING.md（本文件，开发约定）；面向 AI agent 的流程铁律与陷阱清单在根目录 `AGENTS.md`，常用子 agent 定义在 `.zcode/agents/`。
