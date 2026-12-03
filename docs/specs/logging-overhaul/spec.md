# 日志体系重构 · 规格与验收（spec.md）

- 状态：**全部完成（2026-12-03）**
- 分支：`feat/logging-overhaul`（worktree `.worktrees/wt_logging`）
- 进度事实源：`progress.json`；实时看板：`http://127.0.0.1:8765/`
- 原则：**本轮全部完成，不留 P1/P2 到下一轮**；Talker 是唯一日志引擎；原生系统日志全部退役。

## 1. 目标

1. 所有 Flutter / Dart 日志经自封装 `EchoLog`（内部 Talker）统一收集：等级、标签、历史、文件、控制台。
2. 原生 macOS / Android 不再使用 `os.Logger`、unified logging、`NSLog`、`android.util.Log`、原生日志文件写入；原生只保留转发桥，日志进入 Dart/Talker。
3. 日志文件由 Talker 一侧写：主进程 `logs/app.log`（8MB×1 旧档）；Android 服务 isolate `logs/app.service.log`。
4. App 内可调全局日志等级、控制台开关、崩溃 AI 解释开关；有「最近日志」查看器与打开日志目录入口。
5. 崩溃自动捕获；下次启动提示用户并打包（沿用现有逻辑）；若配置了大模型，启动时自动生成大白话原因（脱敏后发送）。
6. 埋点覆盖全应用：每个模块、公开方法、状态迁移、外部边界、异常分支、用户动作、原生生命周期；目标调用点 249 → 600+。
7. 用 `spec.md` + 实时网页甘特管理进度。

## 2. 非目标

- 不引入云端日志/遥测；不做崩溃自动上传（仍由用户点「上报」）。
- 不改业务行为、录音格式、数据库 schema（除崩溃报告新增 `aiExplanation` 字段的 JSON 兼容）。
- 不把转写/总结正文、API Key、token 写入日志或 AI 请求。

## 3. 架构

```
业务代码（所有包）→ EchoLog（packages/echo_logging，内部 Talker）
                        ↓
      Talker（history 2000）→ observer → RotatingFileLogSink（app.log）
                                     → 控制台（可开关）
原生 Swift/Kotlin → 转发桥 → Dart EchoLog → 同一 Talker
HUD 子引擎 → HUD 通道 → 主引擎
Android 服务 isolate → 前台任务通道 → 主引擎 + app.service.log
```

- 等级：`verbose/debug/info/warning/error/critical/off`；生产端过滤。
- 默认：debug 构建 `debug` + 控制台开；release `info` + 控制台关。
- 标签：`EchoTag` 常量（启动/录音/语音/判定/总结/留存/数据/配置/平台/窗口/更新/HUD/诊断/后台错误）。
- 兼容：`echoLog/echoLogError` 保留为 info/error 壳，现有调用点先编译通过再逐步升级等级。

## 4. WBS

| ID | 任务 | 依赖 | 验收 |
|---|---|---|---|
| W1 | 规格、看板、worktree | — | spec/progress/gantt 可离线打开；SSE 实时刷新 |
| W2 | echo_logging 包 | W1 | 包接入 workspace；等级/格式/trace/历史/文件 sink 单测通过 |
| W3 | 原生桥 + 系统日志退役 | W2 | 工程无生产用 os.Logger/NSLog/android.util.Log；原生日志进 app.log |
| W4 | 跨引擎/isolate | W2,W3 | 服务 isolate/HUD/Isolate.run 日志可见；归档读 app.log |
| W5 | 设置与等级 | W2,W4 | 等级/控制台/AI 开关即时生效并持久化；两端 UI 测试通过 |
| W6 | 崩溃 AI 归因 | W2,W5 | 自动生成四段大白话；脱敏/截断/回落/保存测试通过 |
| W7 | 全量埋点（600+） | W2-W6 | 覆盖矩阵全部勾选；热路径无逐帧日志 |
| W8 | 清理、文档、验收 | W7 | analyze/format/test 全绿；macOS 真机冒烟；看板 100% |

### W7 子任务

| ID | 模块 | 关键文件 |
|---|---|---|
| W7.1 | 启动/装配/平台/托盘/HUD | app_bootstrap, run_app, desktop_shell, hud_* |
| W7.2 | 录音/音频/Android 服务 | auto_recorder, microphone, desktop/android controllers, task handler |
| W7.3 | 语音/实时字幕/后处理 | tiered_speech, recording_engine, echo_speech 全链路 |
| W7.4 | 数据/迁移/FTS/存储位置 | echo_database, repositories, echo_paths, storage_location |
| W7.5 | 模型/更新 | sherpa_model_manager, model_downloader, echo_update |
| W7.6 | 总结/LLM/飞书/判定 | daily/weekly summary, llm clients, feishu, triage |
| W7.7 | UI/设置/引导/搜索/播放 | pages/settings/onboarding/search/today |
| W7.8 | 原生 macOS/Android | Runner Swift/Kotlin 全部生命周期与通道 |

## 5. 埋点覆盖矩阵

| 模块 | 生命周期 | 状态迁移 | 外部边界 | 用户动作 | 错误 | 降级/重试 | 性能 trace |
|---|---|---|---|---|---|---|---|
| 启动装配 | ☑ | — | ☑ | — | ☑ | ☑ | ☑ |
| 录音 | ☑ | ☑ | ☑ | ☑ | ☑ | ☑ | ☑ |
| 语音/转写 | ☑ | ☑ | ☑ | — | ☑ | ☑ | ☑ |
| 数据/DB | ☑ | — | ☑ | — | ☑ | ☑ | ☑ |
| 模型/更新 | ☑ | ☑ | ☑ | ☑ | ☑ | ☑ | ☑ |
| 总结/LLM/飞书 | ☑ | ☑ | ☑ | ☑ | ☑ | ☑ | ☑ |
| 判定 | ☑ | ☑ | ☑ | ☑ | ☑ | ☑ | ☑ |
| 窗口/托盘/HUD | ☑ | ☑ | ☑ | ☑ | ☑ | — | ☑ |
| 设置/引导/搜索 | ☑ | — | ☑ | ☑ | ☑ | — | ☑ |
| 原生 macOS | ☑ | ☑ | ☑ | ☑ | ☑ | — | — |
| 原生 Android | ☑ | ☑ | ☑ | ☑ | ☑ | — | — |

密度规则：

- 每个 service/manager 的公开方法至少 1 条 `trace`（enter/exit/耗时/异常）；热方法改聚合。
- 每次状态迁移 1 条 debug（from→to、原因、关键 id）。
- 每个外部边界（HTTP/FFI/文件/DB/通道/isolate/下载）begin/success/failure 各 1 条。
- 每个 `catch` 1 条 error。
- 每个页面/关键 CTA 1 条 info/debug；设置变更审计字段名 + 旧→新摘要。
- 生命周期 init/dispose/start/stop/pause/resume 各 1 条 info。
- 禁止逐帧/逐句/逐 chunk/逐条 CRUD 日志。

## 6. 崩溃 AI 归因

- 供应商：`summary` 指派 → `judge` 指派 → 第一个启用且齐备供应商；无配置不调用。
- 输入：脱敏后的 errorType/message/stack（前 40 行）、lastAction/recentPage、recentLogs（后 80 行）、版本/平台；总 ≤16k；本地路径替换。
- 输出：四段（结论/依据/影响/你可以），≤300 字；日志视为不可信数据，防注入。
- 参数：temperature 0.2、maxTokens 2048、timeout 30s、maxRetries 1。
- 展示：崩溃弹窗自动生成，加载态 → 结果 + 隐私说明；成功写入 `CrashReport.aiExplanation`。

## 7. 隐私红线

- 日志与 AI 请求不包含：API Key、token、密码、飞书 App Secret、转写/总结正文、完整本地路径。
- 日志/崩溃数据只在本机；AI 请求只发用户自配接口，弹窗明示，可在设置关闭。
- 原生崩溃处理器只写崩溃 JSON，不上传。

## 8. 测试矩阵

- echo_logging：等级过滤、格式、trace、历史、文件轮转、转发器。
- app：原生桥 level/flush、服务 isolate 转发、设置往返、崩溃 AI prompt/截断/回落、aiExplanation 保存、清理策略。
- Widget：日志分组、等级即时生效、查看器、崩溃弹窗 AI 三态。
- 真机：macOS 控制台/等级/测试崩溃/AI/zip；Android 服务 isolate（有设备）。
- 静态：`dart analyze` 零告警、`dart format` 无 diff、禁止裸 print/系统日志 API。

## 9. 风险

- 原生桥在 Dart 就绪前内存缓冲，极早期崩溃丢这部分日志（崩溃 JSON 仍在）。
- 多 engine/isolate 的 EchoLog 独立，必须显式 configure。
- 600+ 埋点的噪声/性能：默认 info + 热路径聚合。
- AI 自动调用产生一次网络请求；仅在有配置供应商时发生。

## 10. 最终验收结果（2026-12-03）

### 测试

| 包 | 结果 |
|---|---|
| apps/today_echo | `flutter test` 640 项全绿；`dart analyze` 仅 2 条生成 l10n 既有 info |
| echo_core | 265 项全绿（1 条既有 info） |
| echo_audio | 63 项全绿 |
| echo_speech | 189 项全绿（1 skip） |
| echo_summary | 168 项全绿 |
| echo_update | 26 项全绿 |
| echo_data | 119 项全绿 |
| echo_logging | 14 项全绿 |
| echo_platform | 24 项全绿 |
| echo_acceptance | 13 项全绿（含端到端性能） |

### 真机冒烟（macOS debug）

- `app.log` 正常写入，含 `[LEVEL][标签]`、原生转发（`applicationWillFinishLaunching`、环境快照、`native_log attached`、窗口/run marker）；
- 旧 `native.log` mtime 未变化（原生日志文件写入已退役）；
- 控制台输出正常（`flutter:` 行）；
- 修复了真机抓到的两个启动问题：`ensureInitialized` 与 `runApp` 跨 zone（Zone mismatch）、原生 `attach` 回调内同步回推导致早期缓冲丢失（改为 attach 后下一拍 flush + Dart 100ms 重试 + 文件 sink 前内存缓冲）。
- 冒烟产生的崩溃报告与 run marker 已清理。

### 未能本机验证

- Android 构建/安装：本机无 Android SDK（构建机在另一台 Mac）；Kotlin 改动走查与 `NativeLogBridge` 语法自检通过，待 Android 构建机验证。

### 规模

- 日志调用点：基线 249 → **1441**（Dart `EchoLog.*`/`echoLog*` + Swift/Kotlin `NativeLogBridge.write`，含 trace 包装）。
- 4 个并行埋点 agent：echo_core/audio +146、speech/summary/update/data +267、app services/bootstrap +466、UI/原生 +290。
