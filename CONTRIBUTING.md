# 开发约定

## 仓库结构（pub workspace）

| 目录 | 职责 | 依赖 |
|---|---|---|
| `packages/echo_core` | 领域模型、模块契约（`lib/src/contracts`）、平台无关业务逻辑：录音状态机、后处理流水线、总结调度 | 纯 Dart |
| `packages/echo_audio` | 麦克风采集（record）、WAV 文件输入源、WAV 写盘（wav_io） | echo_core |
| `packages/echo_speech` | sherpa-onnx：Silero VAD、SenseVoice 转写、说话人分离、GTCRN 降噪、模型下载 | echo_core |
| `packages/echo_data` | drift + SQLite：录音、文字稿（FTS5 trigram 检索）、总结、设置；磁盘清理 | echo_core |
| `packages/echo_summary` | OpenAI 兼容大模型总结、飞书云文档 + 消息（只发文字） | echo_core |
| `packages/echo_platform` | 原生插件：macOS 阻止系统空闲休眠（IOPMAssertion） | echo_core |
| `apps/today_echo` | Android + macOS App：界面、后台录音服务、依赖装配 | 以上全部 |

模块之间只通过 `echo_core` 的契约通信，不互相依赖实现。

## 规则

- 每个 Dart 文件顶部用 `///` + `library;` 写明本文件职责。
- 优先使用成熟开源库，不重复造轮子。
- 每个公开类都要有测试；音频相关逻辑用 WAV 文件或合成采样做确定性测试。
- 根目录执行：`flutter pub get`、`dart analyze`（零告警）、`dart format .`、各包 `flutter test` / `dart test`。
- 并行开发使用 git worktree：`.worktrees/<模块>`，分支 `feat/<模块>`。只改自己负责的目录；需要改 `echo_core` 契约时在汇报里说明，由主分支统一合并。
- 根 `pubspec.lock` 由主分支合并时重新生成，合并冲突时以 `flutter pub get` 结果为准。
- 不提交模型文件、录音文件和生成目录。
