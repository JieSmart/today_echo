# 已确认缺陷修复方案（基线 `65feac8`）

## 1. 总览

**核对结论**：清单里 A3、A4、B1 在 `0819e0d` 已修（启动代次、托盘相位基线、写盘前 `SpeechGainNormalizer`），本次不重复改，只保留回归测试。真正待修的是 A1、A2、B2–B6、C1、C2。

**根因簇**
- **A 组＝错误收尾不释放资源 + “中断”被当成“用户停止”**：A1 的 `AutoRecorder._onSourceError` 不 `stop()` 音源，`MicFrameSource.stop()` 无 `try/finally`；A2 把 source done/error 写成 `stopped`，Android 代理收到 `stopped` 停前台服务，启动监听标记也被写成 false。A3/A4 已闭环。
- **B 组＝没有一条统一的“检测→落盘→推流”信号链**：VAD 看原始帧（B2）；实时链路各自再做一套 `StreamingLevelNormalizer`，其底噪只降不升、轻声自我抬高底噪（B3）、稳态噪声被累计成语音（B4）、跨片段不复位（B6）；远程链路完全绕过（B5）。B1 的落盘增益已存在，但下游仍在二次归一化。
- **C 组＝字幕状态与装配**：C1 是 `_shownCommitted` 无条件改小；C2 是引导只装识别档、未写实时字幕选用标记。

**顺序与依赖**
1. **A1+A2 一个 PR**（A2 依赖 A1 的资源释放，否则重建仍可能撞“正在采集”）。A3/A4 只跑回归。
2. **B 专项一个 PR、三个提交**：① echo_core 统一信号链（B2/B3/B4 的核心）；② 删除实时链路二次归一化（B3/B5/B6）；③ 测试与文档。B3/B5/B6 必须在②一起落地。
3. **C1 独立**（`echo_speech` 单文件）。
4. **C2 独立**（引导 + 模型管理器），可与 B 并行。

---

## 2. 逐条方案

### A1 音源报错/停止失败后锁死

**根因（已核对）**
- `auto_recorder.dart:746-759` `_onSourceError` 只置 `_active=false`，不取消订阅、不 `_source.stop()`；`_onSourceDone`（726-743）只 `stop` 不取消订阅。
- `mic_frame_source.dart:126-138` `stop()` 先 `cancel`、再 `recorder.stop()`、最后复位 `_running`；`recorder.stop()` 一抛错，`_running` 永久 true，同一实例再 `start()` 必抛“已在采集中”。

**改法**
- `_onSourceDone`/`_onSourceError` 都先 `await _detachSource()`（内部已 `catch` stop 异常），再收尾片段、发状态。
- `MicFrameSource.stop()` 改为 `try { await subscription?.cancel(); await _recorder.stop(); } finally { _running=false; _controller=null; 关闭 controller; }`，异常在 `finally` 后 rethrow（现有测试口径不变）。

**影响文件**：`packages/echo_core/lib/src/recorder/auto_recorder.dart`、`packages/echo_audio/lib/src/mic_frame_source.dart`。

**必补测试**
- `packages/echo_core/test/recorder_test.dart`：`输入流出错：释放音频源（stopCount+1）并进入 paused`；`输入流结束：释放音频源并进入 paused`；`异常收尾后再次 start 成功`。
- `packages/echo_audio/test/mic_frame_source_test.dart`：`recorder.stop 抛错：_running 复位，随后可重新 start`；`重复 stop 幂等`。

**验收**：`cd packages/echo_core && dart test test/recorder_test.dart`；`cd packages/echo_audio && flutter test test/mic_frame_source_test.dart`，全绿。

**风险/回滚**：低。行为变化是错误后显式关源；回滚即 revert。`stop` 仍向外抛错，调用方 `_detachSource` 已捕获。

### A2 系统打断后不自动恢复

**根因（已核对）**
- `auto_recorder.dart:742/758` source done/error 发 `RecorderStatus.stopped`，没有原因字段。
- `android_recorder_proxy.dart:260-263` 收到 `stopped` 且 `_listenRequested` 为 true 就 `_stopService()`，服务被停，后续自然不录。
- `app_bootstrap.dart:539-540` 对任何 `stopped` 写 `listeningFlag=false`，重启也不恢复。
- 桌面端 `desktop_recorder_controller.dart:279-284`、`315-337` 已能识别 `stopped+非 user` 并退避重建；清单说“桌面看门狗不处理”与 HEAD 不符。

**改法（状态机见 §4）**
- `echo_core/contracts/control.dart` 新增 `kAudioInterruptedPausePrefix = '音频输入中断'`。
- AutoRecorder 的 source done/error 改发 `paused`（`pauseReason: '$kAudioInterruptedPausePrefix：…'`），不再发 `stopped`；`stopReason` 保留作观测。
- 桌面 `_onStallTick`：`kAudioInterruptedPausePrefix` 走 `_scheduleInterruptRecovery`（1s/2s/5s）；`kAudioStartFailedPausePrefix` 维持现有 stall 退避，避免改动既有测试语义。
- Android `EchoRecorderTaskHandler`：构造参数加可注入 `retryDelays`；收到可重试 paused 时按 1s/2s/5s 定时 `_restartEngine`，`listening/recording/level` 到达即重置并取消；`onDestroy` 取消定时器。服务保持运行（前台通知显示“监听中断，正在重试”）。
- 代理不再因 paused 停服务；`stopped` 分支保留为防御。启动标记因 phase 为 paused 而不再写 false，重启可恢复。

**影响文件**：`control.dart`、`auto_recorder.dart`、`desktop_recorder_controller.dart`、`android_task_handler.dart`、`android_recorder_proxy.dart`。

**必补测试**
- `recorder_test.dart`：`输入流结束→paused（reason 前缀）/输入流出错→paused`；`用户 stop 仍→stopped`。
- `desktop_recorder_controller_test.dart`：`onDone/onError → paused → 退避重建回 listening`；`用户 stop 后不复活`（更新现有 599/649 两条断言）。
- `android_task_handler_test.dart`：`source done → paused，服务不停，handler 退避重建`；`用户 stop 取消重试`。
- `android_recorder_proxy_test.dart`：`paused 不清 _listenRequested`（加 `@visibleForTesting` 只读钩子）。
- `tray_boot_phase_test.dart` 已覆盖 A4，跑回归。

**验收**：`cd apps/today_echo && flutter test test/services/desktop_recorder_controller_test.dart test/services/android_task_handler_test.dart test/services/android_recorder_proxy_test.dart test/platform/tray_boot_phase_test.dart`。

**风险/回滚**：行为变化是“设备中断”从 stopped 变 paused 并自动重试。风险是 WAV 测试源读完被当成中断而循环重建——生产只有麦克风源，测试用显式 `stopListening` 收尾；如验收包受影响，可给 AutoRecorder 加 `retryOnSourceEnd` 配置（默认 true）。回滚 revert 该提交。

### A3 启动中停止后麦克风又打开 / A4 托盘相位反

**已修，不改代码**：A3 见 `auto_recorder.dart:284-347` 的 `_generation` 与 `_starting`，桌面 `desktop_recorder_controller.dart:136-164`；A4 见 `desktop_shell.dart:104-145` 构造/`init()` 用 `recorder.current.phase` 做基线，`app_bootstrap.dart:617-620` 启动恢复落定后再建托盘。已有 `recorder_test.dart:273-304`、`desktop_recorder_controller_test.dart:696`、`tray_boot_phase_test.dart` 把守；本次只需跑回归。

### B1 归档 WAV 不放大

**已修，不改代码**：`auto_recorder.dart:452` 写盘/预录前走 `SpeechGainNormalizer`；`packages/echo_audio/test/recording_gain_chain_test.dart` 已回归 #7/#2。注意 B 专项会改这个归一化器的底噪与复位逻辑，必须保证该测试继续绿。

### B2 VAD 用原始帧判断

**根因**：`auto_recorder.dart:450` 先 `_vad.isSpeech(frame)`，452 才归一化；检测永远看不到放大后的信号。

**改法（详见 §3）**：新增 `SpeechDetectGain`，只给 VAD 用的“检测前级”：
- 输入原始帧，输出 `detect = frame × gain`；增益只在 `rms > floor×2` 且非稳态噪声时抬升，目标 0.06、上限 24 dB。
- `_onFrame` 改为 `detect → vad.isSpeech(detect) → writeGain.process(frame, isSpeech: speech) → 写盘/push`。
- 检测前级不落盘、不推流，避免把噪声放大后录进 WAV。

### B3 实时字幕把轻声当底噪

**根因（已核对，并纠正清单数字）**：`live_level_normalizer.dart:81-88` 在 `rms < noiseRms×2 || rms < _minSpeechRms` 时把该帧并入底噪；轻声语音持续低于“底噪×2”就把底噪抬到自己身上，永远过不了 `_speechFloor`（127 行）。清单说“-40 dB 还低于 `_minSpeechRms=0.002`”不成立：-40 dBFS≈0.01，0.002≈-54 dBFS；真正失效区间是约 -50 dBFS 附近及底噪估计被抬高后。

**改法**：**删除实时链路的 `StreamingLevelNormalizer`**（`SherpaLiveTranscriber.push` 170、`SherpaLiveSegmenter.push` 86 改为直接消费 AutoRecorder 已归一化的帧）。B3 不再由这套“二次归一化”负责；轻声能否触发由 B2 的检测前级 + 写盘增益负责。

### B4 稳态噪声被当说话并放大

**根因**：`live_level_normalizer.dart:79-90` 底噪只在“低于 2 倍”时更新，`_speechFloor` 只随底噪上升；`auto_recorder.dart:102-108` 的写盘底噪又“只取更低”，空调/风扇这类持续高于初值的声音会把 `_observedFloorRms` 永远压在默认 -70 dB，增益一路放大（清单实测 13 倍）。

**改法**：统一 `SpeechLevelTracker`（§3）：
- 底噪可向下快跟随、向上慢跟随；稳态帧（16 帧 RMS 变异系数 <0.15）即使 VAD 报人声也参与底噪上抬。
- 写盘增益对“稳态且 `rms < floor×4`”的帧不放大；检测前级同样不抬这类帧。
- 保留 `rms > floor×gate` 才放大的门限，避免底噪本身被放大。

### B5 远程实时字幕绕过归一化

**根因**：`streaming_remote_live_transcriber.dart:254-262` `_appendPcm` 直接 `frame×32767`；它拿到的就是 AutoRecorder 喂的帧。

**改法**：不改 Remote 编码逻辑，改契约与上游——`LiveTranscriber.push` 明确“收到的是已写盘的归一化帧，实现不得二次归一化”；AutoRecorder 写盘成功后 push 的 `output` 即归一化帧。远程自然拿到放大后的采样。`live_transcriber.dart:13-14` 与 `contracts/audio.dart:40-57` 同步改注释。

### B6 归一化状态跨片段残留

**根因**：`live_level_normalizer.dart` 没有 `reset`；`SherpaLiveTranscriber.reset`（195-208）与 `SherpaLiveSegmenter.reset`（98-99）只复位识别/VAD，不复位增益。

**改法**：
- 实时转写器不再持有增益状态（B3/B4 删除后自然消失）。
- 写盘 `SpeechGainNormalizer` 在“自然片段结束”时 `reset()`（`_closeSegment` 增加 `resetGain=true`）；`_rollOver` 传 `false` 保持 60 分钟连续段的增益连续；`_resetSession` 继续复位。
- `SpeechLevelTracker`（底噪学习）跨片段保留，只在新会话 `startListening` 的 `_resetSession` 复位。

**影响文件（B 组）**：`echo_core/.../auto_recorder.dart`（或新 `speech_level.dart`）、`contracts/audio.dart`、`echo_speech/.../live_transcriber.dart`、`live_segmenter.dart`、删除 `live_level_normalizer.dart` 及其 export/测试、`echo_speech.dart`。

**必补测试（B 组）**
- 新增 `packages/echo_core/test/speech_level_test.dart`：
  - `稳态 0.006 RMS 噪声连续 10s（VAD 全程误报人声）不被放大，增益 ≤1.2`；
  - `-30/-40 dBFS 幅度调制语音经检测前级后 VAD 触发，写盘 RMS 落在 0.04–0.15`；
  - `底噪估计可向上跟随空调声`；
  - `安静片段→正常片段：片段边界复位，无削顶`。
- `recorder_test.dart`：`检测前级把 -40dB 轻声送到 VAD`；`写盘/推流拿到同一份放大帧`；`稳态噪声不放大`。
- `packages/echo_audio/test/recording_gain_chain_test.dart`：B1 回归保持；加 `push 帧 RMS 与 WAV 一致`。
- `packages/echo_speech/test/streaming_remote_live_transcriber_test.dart`：`push 的 PCM 与入参逐样本一致`（证明上游已归一化、Remote 不再二次处理）。
- 删除 `live_level_normalizer_test.dart`，其用例迁入 `speech_level_test.dart`。

**验收**：`cd packages/echo_core && dart test`；`cd packages/echo_audio && flutter test`；`cd packages/echo_speech && flutter test`。

**风险/回滚**：中。稳态检测可能把“持续平稳的轻声元音”误判为噪声；参数（16 帧、CV 0.15、`floor×4`）需真机音频复核。实时转写器若被非 AutoRecorder 调用方直接喂原始帧会偏轻——契约已写明只接受写盘帧。回滚按提交 revert，`StreamingLevelNormalizer` 文件可先保留一个版本再删。

### C1 远程字幕重连后重复已显示文字

**根因**：`streaming_remote_live_transcriber.dart:434-442` 无论长短都执行 `_shownCommitted = committed`；服务端重算后 committed 变短，基准被改小，下一轮变长时从短基准续接，重复追加。

**改法**：基准只增不减：
```
if (committed.length > _shownCommitted.length) {
  if (committed.startsWith(_shownCommitted)) append 差集
  else if (committed.startsWith(_displayCommitted)) append 差集
  else append committed.substring(LCP(_displayCommitted, committed))
  _shownCommitted = committed;   // 仅在变长时前移
} // 变短：保持旧基准，不追加
```
已定稿行不回改；前缀完全重算时按最长公共前缀续接，宁可多显示也不重复。

**影响文件**：`streaming_remote_live_transcriber.dart`、对应测试。

**必补测试**：`committed 变短再变长（完全相同前缀）→ 不重复`；`前缀被重算且变长 → 不重复已显示部分`；更新现有 239 行“按字数差续接”期望为 `一二三四五六七八`（LCP=0 时全量续接）。

**验收**：`cd packages/echo_speech && flutter test test/streaming_remote_live_transcriber_test.dart`。

**风险**：前缀被重算时，old display 与 new committed 可能语义重叠（如“你好世界”+“你好啊世界”→“你好世界啊世界”），但不出现逐字重复；彻底去重要做 diff/回改，超出本 issue。

### C2 引导下载模型后实时字幕仍关闭

**根因（已核对）**：`onboarding_page.dart:41-49` 的 `_finish` 只写 `onboardingDone`，从不写 `ConfigKeys.liveAsrModel`；`recording_engine.dart:169` `optionId == null` 直接返回 null。模型页的 `_LiveAsrSection` 在 `model_setup_panel.dart:60-64`，但引导的“开始使用”按钮在它之前，用户可直接完成。

**推荐：默认 `offline-pseudo`，不新增引导步骤**（详见 §5）。

---

## 3. B 组专项设计（统一信号链）

**唯一信号链（AutoRecorder 内）**
```
raw frame
 ├─ SpeechLevelTracker.observe(raw)         # 底噪/稳态估计，跨片段保留
 ├─ SpeechDetectGain.process(raw) → detect  # 只给 VAD
 ├─ VAD.isSpeech(detect) → speech           # 判断只用这一份
 └─ SpeechGainNormalizer.process(raw, isSpeech: speech) → write
       ├─ 写 WAV（B1）
       └─ liveTranscriber.push(write)       # 推流用同一份，禁止二次归一化
```

**职责与参数**
- `SpeechLevelTracker`（echo_core 新文件）：
  - 16 帧 RMS 环形窗；CV<0.15 且 `rms < floor×4` 视为稳态噪声，底噪向 rms 慢跟随（α=0.2）；非稳态且 `rms < floor` 向下跟随（α=0.1）；其余不动。
  - 会话前 16 帧为热身：底噪向观测值 α=0.25 跟随，增益上限 2×，防止开场空调声被直接放大。
  - 暴露 `floorRms`、`stationaryNoise`；只在 `_resetSession` 复位。
- `SpeechDetectGain`：目标 RMS 0.06、上限 24 dB；`rms ≤ floor×2` 或稳态噪声不抬；起音 0.3/释放 0.05；输入输出都不改写原数组。
- `SpeechGainNormalizer`：沿用 -22 dBFS、36 dB、6 dB 噪声门；仅 `isSpeech` 帧放大；稳态且 `rms < floor×4` 不放大；热身期上限 2×；`reset()` 清增益与证据帧，不清 tracker。
- `AutoRecorder._onFrame` 只改 3 行（446-454）：`detect → VAD → write`；`_trackLevel` 仍用原始帧，波形语义不变。

**reset 边界**
| 状态 | tracker | 写盘增益 | 实时转写器 |
|---|---|---|---|
| 新会话 start | reset | reset | 引擎新建 |
| 自然片段结束 | 保留 | reset | reset 只清识别状态 |
| 60 分钟 rollover | 保留 | 保留（连续音频） | reset 只清识别状态 |
| 用户 stop | 保留到下次 start | `_resetSession` 复位 | 引擎释放 |

**为什么能同时解决 B2–B6**：判断看放大后的检测信号（B2）；轻声不再被“不到底噪两倍”自我吞掉（B3）；底噪可向上跟随即稳态噪声不会被累计成语音（B4）；推流复用写盘信号（B5）；实时链路无增益状态、写盘增益按片段复位（B6）。

---

## 4. A 组状态机设计

| 相位 | 语义 | 谁产生 | 看门狗 |
|---|---|---|---|
| `stopped` | 用户明确不要监听（或启动被用户取消） | `stopListening()` | 绝不重建 |
| `listening` | 音源已开、VAD 在跑、无片段 | 源启动成功 | 无帧超时→重建 |
| `recording` | 音源已开、正在写片段 | VAD 触发 | 无帧超时→收尾并重建 |
| `paused` | 用户意图仍是监听，但音源不可用 | 磁盘不足 / 权限 / 启动失败 / 设备中断 | 按原因分流 |

- **用户主动停止 vs 设备中断**：`stopListening()` 是唯一把 `_stopReason` 置 `user` 并允许进入 `stopped` 的入口；source done/error 一律 `paused`，带 `kAudioInterruptedPausePrefix`。
- **桌面**：`DesktopRecorderController` 以 `_wantEngine` 表达用户意图；`kAudioInterruptedPausePrefix` 走 1s/2s/5s 退避，`kAudioStartFailedPausePrefix` 维持现有退避；用户 stop 清 `_wantEngine`，看门狗不再复活。
- **Android**：`AndroidForegroundRecorderProxy` 的 `_listenRequested` 表达用户意图；服务不停，`EchoRecorderTaskHandler` 在服务 isolate 内自行退避重启引擎；`onDestroy`（系统杀服务）仍发“前台服务被系统终止”的 paused，由主 isolate 决定是否让用户手动恢复（Android 14 后台启动限制，不自动拉起）。
- **启动标记**：`app_bootstrap.dart:534-544` 只在 `stopped` 写 false；`paused` 保持 true，重启恢复监听；这与“用户主动停止才不恢复”的产品承诺一致。

---

## 5. C2 产品方案

**推荐：引导完成时默认写 `offline-pseudo`，不新增引导步骤。**

理由：
- 免下载、四档都可用，直接消除“下了 277 MB 却没字幕”的预期落差；
- 段末出字对“全天自动听”够用；流式模型体积/CPU 成本高，应保持可选；
- 不增加引导步骤与测试改造成本；模型页已有完整选择/下载入口。

实现：
- `OnboardingPage._finish` 在 `settings.onboardingDone=true`、`startListening()` 之前：若 `modelManager.liveAsrSelected()==null`，调用 `installLiveAsr(kPseudoLiveAsrOptionId)` 并 `.drain()`；失败只记日志，不阻塞完成。已有选择（含用户重看引导）不覆盖。
- `SherpaModelManager.installLiveAsr` 对 `files.isEmpty` 走快速路径：直接 `_writeLiveAsrSelection` + 一个空文件完成快照，跳过 `_probeAll()` 网络探测（离线也能完成）。
- 引导模型页可加一行文案：“实时字幕默认使用段末出字（免下载），可在设置→本机语音模型更换流式型号。”（`.arb` 中英各一条）。

**迁移策略**
- 新用户：上述默认。
- 已装识别档、但 `liveAsrModel` 为空的老用户：推荐一次性迁移，条件是 `onboardingDone && installedTier!=null && liveAsrSelected==null`，写 `offline-pseudo`，并用新 `ConfigKeys.liveAsrDefaultApplied` 标记只做一次；用户之后主动删除选用不会被反复写回。若担心静默改变行为，可改为“今天页一次性提示条”，但多一处 UI 与状态，默认迁移更简单，且 `offline-pseudo` 无下载成本。
- 已装流式模型用户：安装时已自动写选用，不受影响。

---

## 6. 测试与验收计划

**命令（都在包目录内跑，避免 workspace 根跑丢 shader 资产）**
```
cd packages/echo_core && dart test
cd packages/echo_audio && flutter test
cd packages/echo_speech && flutter test
cd apps/today_echo && flutter test
cd apps/today_echo && dart analyze
dart format --output=none --set-exit-if-changed .
```
逐项再跑对应单文件（见 §2）。

**基线**：当前源码 `test(`/`testWidgets(` 计数约 echo_core 253、echo_audio 57、echo_speech 202、apps 593；上次完整运行记录为 213/53/502（`FIXES.md`，后续补测已增加）。改动前先记录各包实际 passed 数，验收时只增不减。预计新增约 30 条：A 组 8、B 组 14、C1 3、C2 3，其余为断言更新。

**数据安全**：只用临时目录与合成采样/假音源；不读写真实 `~/Library/Application Support/...`，不使用真实密钥，不启动真实前台服务（Android 测试注入 `engineBuilder/sendToMain`）。

**真机验收**（不可替代）：macOS 拔/切麦克风、合盖唤醒；Android 来电/拔耳机；远场 -30/-40 dB 真人声；空调/风扇 10 分钟；引导全流程。

---

## 7. 未知与决策点

1. **A2 的“source done”是否一律可重试**：WAV 验收源读完也会触发 paused。建议生产默认 true；若验收包需要“读完即停”，加配置开关。
2. **Android 系统杀服务是否自动拉起**：Android 14 限制多，建议保持“主 isolate 提示、用户手动恢复”，不自动 `startService`。
3. **B4 稳态判定参数**（16 帧、CV 0.15、`floor×4`）需用真实空调/风扇与轻声语音样本定标；合成测试只能守边界。
4. **C2 老用户是否静默迁移**：推荐一次性迁移+标记；若主控要求“绝不改变老用户行为”，改为提示条。
5. **C2 在低端 Android 上默认 pseudo 的 CPU/耗电**：需真机跑中/低档确认；若不可接受，改为“仅桌面默认，Android 引导内选择”。
6. **`record` 插件在 macOS/Android 上拔设备到底发 onDone 还是 onError**：需真机各验一次；两种都已归入 paused，但重试退避次数可能不同。
7. **B2 清单里“-30 dB 只有 0.23%”有误**：-30 dBFS≈3.16% 满幅；方案按真实 RMS 设计，不按清单数字。
eError)`，用户意图仍为监听；**不清监听标记**；桌面/Android 看门狗按退避重建。若多次失败，保持退避封顶重试并记日志，不静默放弃。
- **Android 职责**：服务 isolate 的 handler 负责引擎级重试（即使主 isolate 被划走）；主 isolate 代理只负责前台服务生命周期与状态转发，非 user stopped 不停服务。用户 stop 命令必须取消所有重试定时器。
- **桌面职责**：现有 `DesktopRecorderController` 继续负责无帧停滞与异停重建；A1 修好后旧源会被释放，重建不再撞设备占用。
- **A3**：桌面/核心代次已具备；Android 代理补 `_generation`，每个 await 后复查意图。

## 5. C2 产品方案（推荐）

默认 `offline-pseudo`，并在引导第 3 步把实时字幕小节放在“开始使用”之前；不强制用户选择。新装用户档位下载完成即写默认；老用户启动时一次性补写；显式删除写空串哨兵，默认逻辑永不覆盖。这样既解决“下载完 277MB 仍无字幕”的预期落差，也不增加引导摩擦。

## 6. 测试与验收计划

- 命令（包目录内跑，避免 workspace 根 shader 资产问题）：
  - `cd packages/echo_core && dart test`
  - `cd packages/echo_audio && flutter test`
  - `cd packages/echo_speech && flutter test`
  - `cd apps/today_echo && flutter test`
  - `cd apps/today_echo && dart analyze`；根目录 `dart format --output=none --set-exit-if-changed .`
- 基线（静态计数，实际以运行器为准）：core 253、audio 57、speech 202、data 121、summary 168、update 22、acceptance 13、app 593，合计约 1429。预计新增/改写 30—36 条（A 10—12、B 14—16、C 6—8），删除 `live_level_normalizer_test.dart` 6 条并由 core 新用例替代。
- 不碰真实用户目录/密钥：测试用临时目录、合成采样、fake source、本地 mock WebSocket；真机验证单独进行。

## 7. 未知与决策点

1. **C2 默认策略**：推荐默认 pseudo；若主控要求“用户显式选择”，则改为引导内必选步骤，迁移逻辑仍需保留。
2. **Android 自动重试策略**：默认持续退避重试（1s/2s/5s，封顶 30s），不因连续失败降级，仅用户主动 stop 才取消。若主控出于耗电要求降级，备选是连续失败 10 次后转 `paused` 等用户点继续——**默认不采用**，需拍板。
3. **B 组阈值**：`minSpeechRms`、稳态窗口、调制阈值需用真实远场/风扇 WAV 校准；`models_integration_test` 的真模型用例可作参考，但需补样本。
4. **契约变更**：`RecorderStatus.stopReason` 是公开契约变化，需主控确认；若不接受，退化为 app 层 `AppLocalState` 记录“最近一次用户操作”并让 Android 代理自行维护意图，但跨 isolate 仍需编码原因，复杂度更高。
5. **真机验证**：macOS 拔耳机/显示器麦克风断流、Android 来电/蓝牙切换/Doze、前台服务被杀；需在实现后各跑一次。
6. **文档同步**：实现后更新 `docs/bug-inventory-2026-12-02.md` 与 `FIXES.md` 的状态，避免下一轮重复排查；`docs/CONTRIBUTING.md` 的录音状态/实时字幕备注补 `stopReason` 与“归一化唯一权威在 AutoRecorder”。

## 风险与回滚总则

- A 组先修 A1，再开 Android 自愈；否则重试会撞旧设备占用。
- B 组必须在同一分支内先落统一归一化器、再接 AutoRecorder、最后删内层归一化；中间任一步单独上线都会造成双重增益或远场回退。回滚点：保留旧 `SpeechGainNormalizer` 与 `StreamingLevelNormalizer` 文件一个版本，开关配置可退回。
- C1/C2 均为局部改动，单测覆盖后可独立回滚。
