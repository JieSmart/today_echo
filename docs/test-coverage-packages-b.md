# package 层测试补齐 · 第二批（test/coverage-zcode）

基线：`2b372f1`；分支：`test/coverage-zcode`；工作树：
`/Users/jiesmart/CodeProjects/today_echo/.worktrees/tests-zcode`。
本批只改 `packages/echo_core`、`packages/echo_speech`、`packages/echo_summary`；
`apps/today_echo` 未改（为确认远程 ASR 回落行为，只运行了已有的 app 测试，
未编辑任何 app 文件）。

## 状态汇总

| # | 条目 | 状态 | 说明 |
|---|------|------|------|
| 1 | echo_speech 模型缺失/损坏、WAV 损坏、ONNX 加载失败、远程 ASR 回落、diarizer 失败 | 完成 | 新增输入/模型预检与 15 个失败路径用例；远程回落由已有 app 测试实跑确认 |
| 2 | models tag 默认跳过、显式运行 | **完成（有命令差异）** | `@Tags` 之前放在 `main` 上实际未给测试打 tag，已移到 `library`；默认 skip；运行需 `--tags models --run-skipped`，原因见下 |
| 3 | echo_summary Claude max_tokens 降级、飞书空内容 | 完成 | Claude 128000→8192 两例；飞书空/全空白/只有标题三例，均不创建文档 |
| 4 | echo_core transcript/control 边界与启动代次 | 完成 | 空转录、plainText、等值/哈希、暂停原因、LiveUtterance、PipelineProgress、stop 作废在途启动 |
| 5 | 三包测试与覆盖率、最终循环 | 完成 | 三包默认测试全绿；覆盖率前后见下 |

## 逐条改动与测试

### 1. echo_speech 失败路径

生产代码（最小修复）：

- 新增 `lib/src/media_validation.dart`：
  - `ensureReadableWav`：路径为空/不存在/小于 44 字节/非 RIFF-WAVE/读不了，抛带路径与原因的中文 `StateError`，不再让 sherpa 把损坏 WAV 读成 0 Hz 后报「只支持 16 kHz」或静默出空稿。
  - `ensureModelArtifacts`：检查转写/分离所需模型是否存在、非空；`.onnx` 小于 1 KB 视为下载中断的截断文件。缺失时一次列出全部缺失路径，并提示重新下载或切换档位。
- `SpeechModelPaths` 增加 `transcriptionModelFiles` / `qwen3Artifacts` / `diarizationModelFiles`，把各档依赖集中到模型清单。
- `TieredTranscriber.transcribe` / `transcribeMultiPass`：在启动 isolate 前预检 WAV 与模型。
- `SherpaDiarizer.diarize`：同样预检，并改成 `async`，让预检错误走 Future 通道而不是同步抛出（契约返回 Future）。
- `native_init.dart`：把回退目录选择抽成纯函数 `selectFallbackLibPath`，保留 `SHERPA_ONNX_PATH` 优先、pub-cache 最高版本回退；完全缺失返回 null，上层仍抛「无法定位 sherpa-onnx 原生库」。
- `models_integration_test.dart`：`@Tags(['models'])` 从 `main` 上方移到 `library` 指令前（这是本次发现的真问题：原位置在 package:test 下不会给测试打 tag）。
- `dart_test.yaml`：`models` tag 增加 `skip`，默认不执行、不跑 `setUpAll`、不下载 1.6 GB 模型。

测试 `test/failure_paths_test.dart`（15 例，全部默认测试，不加载真实模型）：

- WAV 不存在、垃圾内容、头被截断（<44 字节）三种可读错误；
- 模型文件不存在、ONNX 被截断两种可读错误；
- 多路转写原始音频损坏、原始路径为空；
- 非 16 kHz WAV 仍抛采样率 `ArgumentError`；
- diarizer 的 WAV 缺失、WAV 损坏、分离模型缺失；
- 原生库回退：覆盖路径优先、覆盖失效回落 pub-cache 最高版本、完全缺失返回 null、真实环境能定位 `sherpa_onnx_macos` 目录。

远程 ASR 失败回落本机：该逻辑不在 `echo_speech`，而在 app 层
`apps/today_echo/lib/services/tiered_speech.dart`（`_DynamicTranscriber`），
按约束未改 app。已实跑仓库内已有的
`apps/today_echo/test/services/tiered_speech_test.dart`（6 例全过），其中
「远程失败：回退本机路径（报未下载模型）」直接覆盖了该回落；本包内同时新增
了远程/本机两侧失败输入的包层用例。

### 2. models tag 与默认跳过

验证命令与结果：

```text
# 默认：真实模型测试被跳过，setUpAll 不跑、不下载
cd packages/echo_speech && flutter test            -> +186 ~1，All other tests passed!
# 显式：tags + run-skipped 才执行（本次只跑 Silero 组做门控验证）
cd packages/echo_speech && flutter test --tags models --run-skipped --name 'SileroVoiceDetector'
                                                    -> +2，All tests passed!
```

**命令差异（必须记录）**：package:test 的 `--tags` 只做筛选，不会解除 tag 上的
`skip`。要同时满足「默认不下载」与「可显式运行」，标准做法是 tag 默认
`skip` + `--run-skipped`，因此实际运行命令是
`flutter test --tags models --run-skipped`；只写 `--tags models` 会显示
skipped。没有采用「默认 exclude_tags」方案，因为 CLI 无法覆盖配置文件里的
exclude（include 取交集、exclude 取并集），会导致 `--tags models` 也永远被排除。
如果必须保持 `--tags models` 单词可运行，只能改测试组织方式（例如模型测试
移出默认 test 目录、用单独路径运行），会偏离现有文档约定，未擅自改动。

### 3. echo_summary 负面用例

生产代码（最小修复）：`lib/src/feishu/feishu_summary_publisher.dart`

- `markdown.trim().isEmpty` 直接抛 `FeishuPublishException(step: '转换 Markdown',
  message: '总结内容为空，未创建飞书文档')`，不初始化客户端、不创建文档。
- 转换后若只有标题/分割线、没有任何正文块（段落/列表/代码块），抛
  `总结只有标题、没有正文，未创建飞书文档`。这样空文档不会在飞书里留下，
  也不会发一条「已推送」的误导消息。

测试：

- `test/claude_summary_generator_test.dart` 新增 2 例：
  - 400 `max_tokens is too large: 128000` → 第二次请求带 8192，成功返回降级总结；
  - 降级后仍被拒 → 原样抛 `SummaryException`，只请求两次，不无限降级。
- `test/feishu_summary_publisher_test.dart` 新增「空内容不创建文档」组 3 例：
  空字符串、全空白、只有标题（含二级标题）。三例都断言：
  抛 `FeishuPublishException(step: '转换 Markdown')`，且
  `createDocument` / `createBlocks` / `sendMessage` 一次都没调用。
  原有「空 Markdown 概览为空字符串」随行为变更改为负向断言，未删除测试文件。

### 4. echo_core 契约/状态

新增 `test/transcript_contract_test.dart`（11 例）：

- 空转录 `plainText == ''`（不是换行）；
- 纯空白句原样保留（清理是转写层职责）；
- `savedAt` 不参与 `plainText`、参与相等性；
- 句子列表逐项/顺序相等、`recordingId`、空转录等值；
- `toString` 只报句数、不泄露文本；
- `Utterance.duration`、`copyWith` 保留未传字段、`copyWith(speaker: null)`
  不清除已归属说话人、等值四字段。

新增 `test/control_contract_test.dart`（10 例）：

- `kAudioStartFailedPausePrefix` 稳定、可被识别为可自动重试；磁盘不足原因不带该前缀；
- paused 保留原因、恢复 listening 清空原因；
- `RecorderStatus` 等值含片段/开始时间/原因，`stopped` 无残留；
- `LiveUtterance` copyWith/partial 等值/默认定稿；
- `PipelineProgress.idle` 非 busy、有 current 才 busy（即使 pending=0）、等值。

`test/fakes.dart` 给 `FakeFrameSource` 增加可选 `startGate`；`test/recorder_test.dart`
新增「启动代次（stop 作废在途启动）」2 例：

- 慢启动被 stop 抢先：源打开后立即关闭，最终 stopped，`stopCount == 1`（不泄漏麦克风）；
- 慢启动被 stop 抢先且随后启动失败：不把 stopped 覆盖成 paused。

## 覆盖率前后

命令：在各包目录 `flutter test --coverage`，统计 `coverage/lcov.info` 的
`DA` 行命中率（默认测试，不含 `models` tag）。

| 包/文件 | 改前 | 改后 |
|---|---:|---:|
| echo_core 总体 | 1375/1621 = 84.8% | 1416/1621 = 87.4% |
| `contracts/control.dart` | 12/37 = 32.4% | 27/37 = 73.0% |
| `models/transcript.dart` | 7/36 = 19.4% | 30/36 = 83.3% |
| echo_speech 总体 | 1042/1778 = 58.6% | 1118/1834 = 61.0% |
| `asr/tiered_transcriber.dart` | 35/202 = 17.3% | 50/202 = 24.8% |
| `diarization/sherpa_diarizer.dart` | 0/143 = 0.0% | 4/145 = 2.8% |
| `media_validation.dart` | 新增 | 28/32 = 87.5% |
| `native_init.dart` | 未单列 | 22/23 = 95.7% |
| `model_manifest.dart` | 未单列 | 44/63 = 69.8% |
| echo_summary 总体 | 885/1035 = 85.5% | 891/1039 = 85.8% |
| `llm/claude_summary_generator.dart` | 97/131 = 74.0% | 100/131 = 76.3% |
| `feishu/feishu_summary_publisher.dart` | 41/42 = 97.6% | 44/46 = 95.7% |

说明：

- 行覆盖率分母随新增生产代码增长（speech +56 行、summary +4 行），百分比不等于
  绝对覆盖行数；publisher 绝对覆盖从 41 行升到 44 行，因新增两条空内容分支而
  分母涨到 46。
- `tiered_transcriber` / `sherpa_diarizer` 的原生推理主路径无法在默认测试里跑
  （会加载真实模型），默认覆盖率只能覆盖预检与纯逻辑；真实模型路径在
  `models` tag 套件里。本批没有为了数字把真实模型测试改成默认运行。

## 实际测试输出

最终循环（按任务要求，PATH 前置了工作树内可写的 Flutter SDK shim，因为本机
Flutter 安装目录对当前沙箱只读；命令语义与 `flutter test` 一致）：

```text
=== echo_core ===    00:03 +253: All tests passed!
=== echo_speech ===  00:01 +186 ~1: All other tests passed!   # 1 个 suite 为 models tag 跳过
=== echo_summary === 00:01 +168: All tests passed!
LOOP_EXIT:0
```

补充实跑：

- `flutter test --coverage` 三包均通过（echo_core 253、echo_speech 186+1 skip、echo_summary 168）。
- `flutter test --tags models --run-skipped --name 'SileroVoiceDetector'` 通过 2 例，确认 tag 门控与真实模型可显式运行。
- `dart analyze packages/echo_core packages/echo_speech packages/echo_summary`：0 error / 0 warning；仅 1 条既有 `prefer_single_quotes` info（`echo_core/test/crash/crash_report_test.dart`，非本批文件）。
- `apps/today_echo/test/services/tiered_speech_test.dart` 6 例通过（只运行、未改 app）。

## 未完成/未覆盖项

1. **`--tags models` 单独运行不生效**：如 §2 所述，package:test 的 tag `skip` 需要
   `--run-skipped` 解除。当前可用命令为 `flutter test --tags models --run-skipped`；
   若要严格只用 `--tags models`，需要调整测试目录/配置组织，未擅自改动。
2. **真实模型全套未跑**：只跑了 SileroVoiceDetector 2 例做门控验证；三档转写、
   实时字幕、分离、降噪的真实模型套件需要 1.6 GB 模型与较长耗时，按「默认跳过、
   真实模型测试不阻塞常规测试」的口径未在本批全量执行。
3. **远程 ASR 回落的组合逻辑不在包层**：实现与既有测试都在 app 层，本批遵守
   「不碰 apps/today_echo」只运行未修改；echo_speech 包内覆盖的是远程请求失败
   与本地输入/模型失败两侧。
4. **原生库缺失的端到端异常**：回退目录选择函数已覆盖「完全缺失 → null」，
   但 `ensureSherpaBindings` 真正加载失败依赖进程环境，默认测试无法在不破坏
   当前测试机绑定的前提下模拟；实际失败提示路径由既有实现保留。
5. `tiered_transcriber` / `sherpa_diarizer` 默认行覆盖率仍低，原因是原生推理
   主路径无法脱离真实模型执行，不代表失败路径未覆盖。

PACKAGE_TESTS_B_DONE
