# 今日回响 · 12 条已确认缺陷修复方案

> 只读核对 HEAD `65feac8`，未修改任何文件。先给结论：**清单里有 5 条已在 `0819e0d` 修复，不能重复改**；真正要动的是 A1/A2 的状态语义、B2/B3/B4/B6 的增益所有权、C1 的去重基准、C2 的默认选用。

## 1. 总览

### 1.1 真实状态核对

| 条目 | 当前代码状态 | 关键位置 |
|---|---|---|
| A1 音源错误后锁死 | **未修**：`_onSourceError` 不释放 source；`MicFrameSource.stop` 无 `try/finally` | `auto_recorder.dart:746-759`、`mic_frame_source.dart:126-138` |
| A2 系统打断不恢复 | **部分修**：桌面已有 stopped 自愈；Android 代理仍停服务；启动标记被写成 false | `desktop_recorder_controller.dart:279-285`、`android_recorder_proxy.dart:259-263`、`app_bootstrap.dart:540` |
| A3 启动中停止又开麦 | **已修**：启动代次 + 在途 Future；桌面控制器同代次 | `auto_recorder.dart:284-334,350-375`、`desktop_recorder_controller.dart:136-164` |
| A4 托盘相位反 | **已修**：构造/初始化读 `current.phase`，bootstrap 等恢复落定再建托盘 | `desktop_shell.dart:113-119,136-139`、`app_bootstrap.dart:617-619` |
| B1 WAV 不放大 | **已修**：写盘前 `SpeechGainNormalizer`，-30 dB 链路测试已存在 | `auto_recorder.dart:452`、`recording_gain_chain_test.dart:132` |
| B2 VAD 用原始帧 | **未修**：VAD 仍吃 raw，增益在判断之后 | `auto_recorder.dart:450-452` |
| B3 轻声永远不放大 | **未修/被 B1 掩盖**：底噪自抬高 + 绝对门限；生产链路实际是二次归一化 | `live_level_normalizer.dart:81-89,127-133` |
| B4 稳态噪声被放大 | **未修**：高于门限的稳态声持续累计为语音，最高 +30 dB | `live_level_normalizer.dart:85-88` |
| B5 远程不归一化 | **间接已修**：`AutoRecorder` 推给 `LiveTranscriber` 的已是放大帧 | `auto_recorder.dart:665`、`streaming_remote_live_transcriber.dart:255-262` |
| B6 状态跨片段残留 | **未修**：`StreamingLevelNormalizer` 无 reset；两个 reset 都没清它 | `live_transcriber.dart:196-205`、`live_segmenter.dart:99` |
| C1 重连重复字 | **未修**：`_shownCommitted` 无条件变小 | `streaming_remote_live_transcriber.dart:434-441` |
| C2 引导后字幕默认关 | **未修**：引导页已展示实时字幕小节，但完成时不写选用 | `onboarding_page.dart:41-48,76-89`、`model_setup_panel.dart:62-64` |

### 1.2 根因簇与修复顺序

- **簇 1：录音生命周期（A1+A2）**。根因不是单点，而是 `stopped` 同时表示“用户关掉”和“设备掉了”。必须先统一状态语义，再补 source 释放。A1、A2 必须同一分支、相邻提交，否则测试会互相打架。
- **簇 2：增益所有权（B1-B6）**。根因是“判断、放大、再放大”散落在三层：`AutoRecorder` 放大一次，`SherpaLiveTranscriber`/`SherpaLiveSegmenter` 又各有一个 normalizer。B1 已修，但没把所有权收口。B2/B3/B4/B6 必须一次设计，不能逐 issue 打补丁；B5 只需契约测试，**不要给 Remote 再加一层增益**，否则会二次放大。
- **簇 3：字幕与配置（C1、C2）**。互相独立，可各开一个小提交。

**建议顺序**：A1+A2 → B 专项 → C1 → C2。A3/A4/B1/B5 不改代码，只补回归与验收。A 与 B 都改 `auto_recorder.dart`，必须串行。

---

## 2. 逐条方案

### A1 音源报错/停止失败后锁死

**根因**：`_onSourceError` 只上报、收片段、置 stopped，没有取消订阅、没有 `_source.stop()`；`MicFrameSource.stop()` 先 `await subscription.cancel()` 再 `await _recorder.stop()`，任一步抛错就跳过 `_running=false`，下一次 `start()` 在 `mic_frame_source.dart:72` 直接抛 `StateError`。`_onSourceDone` 也只 stop source，不清 `_subscription`。

**改法**：`AutoRecorder` 增加 `_abortSource()`（等价 `_detachSource`：置空订阅→cancel→`source.stop()` 包 try/catch→上报）；`_onSourceDone`/`_onSourceError` 都改调它。`MicFrameSource.stop()` 改成 try/finally：`_running=false`、`_controller=null`、`controller.close()` 全部放进 `finally`；加 `_stopFuture` 去重，重复 stop 幂等；`start()` 的失败回滚也走同一收尾。

**影响文件**：`packages/echo_core/lib/src/recorder/auto_recorder.dart`、`packages/echo_audio/lib/src/mic_frame_source.dart`。

**必补测试**：`recorder_test.dart` 新增“源出错后释放 source，可再次 start”“源出错进入 paused 而非 stopped”“用户 stop 仍为 stopped”；`mic_frame_source_test.dart` 新增“recorder.stop 抛错仍复位 running/controller”“重复 stop 幂等”“start 失败后可再次 start”。

**验收**：`cd packages/echo_core && dart test test/recorder_test.dart`；`cd packages/echo_audio && flutter test test/mic_frame_source_test.dart`，全绿。

**风险/回滚**：低。行为变化是错误后不再锁死；回滚单文件即可。不改变 UI。

### A2 系统打断后不自动恢复

**根因**：`_onSourceDone`/`_onSourceError` 把非用户停止写成 `stopped`（`auto_recorder.dart:730-742,751-758`）。桌面控制器靠 `stopReason` 兜住了 stopped，但 Android 代理在 `android_recorder_proxy.dart:259-263` 看到 stopped 就停前台服务；bootstrap 又在 `app_bootstrap.dart:540` 把 listening 标记写 false，导致重启不恢复。桌面 `levels` 监听对 0 电平也重置退避，暂停时会打乱重试节奏。

**改法**：新增 `kAudioInterruptedPausePrefix`；非用户 source done/error 统一发 `paused(reason: 音频输入中断：…)`，保留 `stopReason` 仅作观测。桌面 `_onStallTick` 的 `retryablePause` 改为“启动失败或音频中断”两类；`levels` 只在 `level > 0` 时清退避。Android 删除“stopped 就停服务”分支；前台服务内 `EchoRecorderTaskHandler` 对 paused+可重试原因做与桌面同构的退避 `_restartEngine`，用户 `stopListening` 时 `_listenRequested=false` 不重建。bootstrap 只在 `stopped` 写 false，`paused` 不动标记。

**影响文件**：`auto_recorder.dart`、`contracts/control.dart`、`desktop_recorder_controller.dart`、`android_recorder_proxy.dart`、`android_task_handler.dart`、`app_bootstrap.dart`。

**必补测试**：桌面现有 `desktop_recorder_controller_test.dart:599,649` 改为“onDone/onError → paused → 自动回 listening”；新增“paused 期间 0 电平不重置退避”“主动 stop 后不重建”。Android `android_recorder_proxy_test.dart` 新增“paused 不停前台服务”“stopped 仅用户停止才停服务”；`android_task_handler_test.dart` 新增“paused 退避重建”“用户 stop 不重建”。`app_bootstrap_failure_test.dart` 新增“paused 不写 listening=false”。

**验收**：上述三包对应测试全绿；真机拔耳机/来电后 1-5 秒回 listening，杀 App 重启仍恢复。

**风险/回滚**：中。UI 会从“已停止”变“已暂停（音频输入中断）”，需同步 l10n；Android 后台重启受系统限制，真机验证。回滚恢复 stopped 语义即可，但 listening 标记问题会回来。

### A3 启动中停止又开麦（已修，只补回归）

**根因**：已由启动代次解决；`stopListening` 会等 `_starting`，启动协程发现代次失效后关闭刚打开的 source（`auto_recorder.dart:324-333`）。桌面控制器同样有代次（`desktop_recorder_controller.dart:136-164`）。

**改法**：不改状态机。只把 `MicFrameSource.stop` 做成幂等（A1），避免取消路径二次 stop 抛错。

**测试**：保留 `recorder_test.dart:273` 与 `desktop_recorder_controller_test.dart:693`；新增“启动中 stop，源 start 延迟返回后只 stop 一次、不再订阅”。

**验收**：`cd packages/echo_core && dart test test/recorder_test.dart`；`cd apps/today_echo && flutter test test/services/desktop_recorder_controller_test.dart`。

**风险/回滚**：无行为变化。

### A4 托盘相位不一致（已修，只补回归）

**根因**：已由 `TrayController` 构造/`init()` 读 `recorder.current.phase`，bootstrap 在恢复监听 Future 落定后才建托盘解决。

**改法**：不改。可选加固：`update()` 内部串行化，避免快速相位变化时 `setIcon`/`setContextMenu` 完成顺序颠倒；非必需。

**测试**：`apps/today_echo/test/platform/tray_boot_phase_test.dart` 已有 listening/recording 基线用例；补“init 前相位已变”“连续 listening→recording→paused 菜单最终一致”。

**验收**：`cd apps/today_echo && flutter test test/platform/tray_boot_phase_test.dart`。

**风险/回滚**：无。

### B1 WAV 不放大（已修，重构中保持）

**根因**：`_onFrame` 在写盘/预录前调用 `SpeechGainNormalizer.process`（`auto_recorder.dart:452`），-30 dB 语音已可听；`recording_gain_chain_test.dart:132` 已覆盖。

**改法**：不重复加增益。B 专项只把它改名为统一 `AdaptiveLevelNormalizer` 的一个入口，保持“人声帧放大、底噪原样、峰值 clamp”。

**测试**：保留现有链路测试；补 `-40 dBFS` 与“段边界后正常说话不削顶”。

**验收**：`cd packages/echo_audio && flutter test test/recording_gain_chain_test.dart`。

**风险/回滚**：重构风险；回滚保留旧类即可。

### B2 VAD 用原始帧，远场整段不录

**根因**：`final speech = _vad.isSpeech(frame)` 吃 raw（`auto_recorder.dart:450`），-30 dB 语音过不了 Silero 的绝对能量判定；增益在判断之后，形成死循环。

**改法**：`AdaptiveLevelNormalizer.analyze(frame)` 维护自适应底噪与 SNR；录音判定改为 `speech = _vad.isSpeech(raw) || analyzer.isSpeechCandidate(raw)`。候选条件：`SNR ≥ 8 dB`、绝对 RMS 高于最低有效电平、且不是持续平稳噪声（能量调制/过零率/谱平坦度任一通过）。**VAD 始终吃 raw，绝不吃放大后的帧**，避免增益反馈把噪声推成语音。

**测试**：`packages/echo_core/test/level_normalizer_test.dart` 新增“-30/-40 dB 语音可判人声”“0.006 稳态噪声 10 秒不判人声”“安静房间不出假触发”；`recorder_test.dart` 新增“-40 dB 语音触发片段并落盘”。

**验收**：core/audio 测试全绿；用真实远场 WAV 回放，片段生成且 WAV RMS 进入 -30~-18 dBFS。

**风险/回滚**：误触发风险；给 `RecorderConfig` 加 `vadEnergyFallback` 开关，默认开，可关回旧行为。

### B3 实时字幕轻声不放大

**根因**：`live_level_normalizer.dart:81` 用“不到底噪 2 倍”更新底噪，轻声自己把底噪抬高；`_minSpeechRms=0.002` 是绝对门限。注意：**-40 dBFS 的 RMS≈0.01，并不低于 0.002**，清单里“-40 dB 低于门限”数量级不准确；真正锁死发生在更低电平或底噪被抬高之后。

**改法**：不再让 `SherpaLiveTranscriber`/`SherpaLiveSegmenter` 各自归一化。生产链路统一由 `AutoRecorder` 输出已放大帧，下游删除 normalizer；若保留独立使用，则门限改成相对底噪（`max(noise*2, 0.0008)`），底噪只允许缓慢下降或受限上升。

**测试**：`live_level_normalizer_test.dart` 新增“底噪 0.003 下 -40/-45 dB 轻声增益 >4”“底噪不被轻声抬高”；`live_transcriber_test.dart` 新增“输入已是目标电平时不再二次放大”。

**验收**：`cd packages/echo_speech && flutter test test/live_level_normalizer_test.dart test/live_transcriber_test.dart`。

**风险/回滚**：删除下游归一化会改变直接调用者的输入契约；在 `LiveTranscriber.push` 文档写明“接收已条件化 PCM”。回滚恢复类即可。

### B4 稳态噪声被当说话并放大

**根因**：`live_level_normalizer.dart:85-88` 只要 `rms > _speechFloor` 就累计 `_speechFrames`，空调/风扇持续高于门限，8 帧后抬增益，最高 30 dB；没有稳态检测，也没有“非语音时快速回落”。

**改法**：`AdaptiveLevelNormalizer` 增加 1 秒能量历史与平稳度：`modulation = std(rms)/mean(rms)`；`modulation < 0.12` 且持续超过 60 帧时判稳态，不累计语音、增益快速释放到 1。增益上限从 30 dB 降到 24 dB，并加“单次连续放大不超过 3 秒”的熔断。

**测试**：新增“0.006 恒定噪声 10 秒增益=1”“白噪声不触发片段”“稳态噪声后正常说话 0.3 秒内恢复增益”。

**验收**：core/audio 测试全绿；办公室空调实录 5 分钟不产生空片段。

**风险/回滚**：持续元音可能被误判稳态；用 60 帧宽限 + VAD 优先兜底。可回滚增益上限/平稳度阈值。

### B5 远程实时字幕绕过归一化

**根因**：`RemoteLiveTranscriber._appendPcm` 确实直接 `float×32767`（`streaming_remote_live_transcriber.dart:255-262`），但它的输入来自 `AutoRecorder._write`，而 `_write` 收到的是已放大的 `output`（`auto_recorder.dart:474,665`）。所以端到端**当前已归一化**，缺的是契约与测试。

**改法**：**不在 Remote 里再挂 normalizer**，否则二次放大。把“推流输入必须是已条件化 PCM”写进 `LiveTranscriber` 契约；`RemoteLiveTranscriber` 加调试断言/日志（仅 debug）检查输入 RMS 是否长期低于 -50 dBFS。

**测试**：`streaming_remote_live_transcriber_test.dart` 新增“-30 dB 输入经 AutoRecorder 后发出的 PCM RMS 明显高于原始值”“reset 后新片段不继承旧增益”。

**验收**：`cd packages/echo_speech && flutter test test/streaming_remote_live_transcriber_test.dart`；远程服务实录远场可出字。

**风险/回滚**：无代码行为变化；若未来有调用方绕过 AutoRecorder，需在装配层统一。

### B6 归一化状态跨片段残留

**根因**：`StreamingLevelNormalizer` 没有 reset；`SherpaLiveTranscriber.reset`（`live_transcriber.dart:196-205`）和 `SherpaLiveSegmenter.reset`（`live_segmenter.dart:99`）都只清识别器/VAD，不清 `_gain/_noiseRms/_speechRms`。

**改法**：统一 normalizer 增加 `reset({bool keepNoiseFloor = true})`；`AutoRecorder._closeSegment` 在文件关闭后 reset（这样下一段预录从增益 1 开始），`_resetSession` 全量 reset；下游若保留 normalizer，其 `reset()` 必须调用它。段内正常说话用“快速释放”（`desired < gain` 时 alpha≈0.5/帧），避免上一段高增益削顶。

**测试**：`live_level_normalizer_test.dart` 新增“轻声段→正常段，首帧不削顶、0.3 秒内增益回 1”；`recorder_test.dart` 新增“连续两段，第二段开头 RMS 不超过 1.0”。

**验收**：core/speech 测试全绿；真机录“轻声一句话 + 正常一句话”，第二段首词不爆音。

**风险/回滚**：段边界重置会让极轻的首词放大慢半拍；可接受。回滚只删 reset 调用。

### C1 远程字幕重连后重复已显示文字

**根因**：`_mergeCommitted` 在 `streaming_remote_live_transcriber.dart:441` 无条件 `_shownCommitted = committed`。服务端重连后 committed 变短，基准跟着变短；下一轮变长时从短基准续接，重复追加。

**改法**：`_shownCommitted` 只增不减：仅当 `committed.length >= _shownCommitted.length` 时更新；追加仍用 `substring(_shownCommitted.length)`。前缀不一致时记日志，不把基准改小。可选再加“与 `_displayCommitted` 的最长公共前缀”兜底，但最小修复已够。

**测试**：`streaming_remote_live_transcriber_test.dart` 新增“committed 3 字→2 字→5 字，不重复”“重连后 committed 变短再恢复原长，不追加”；现有 `:239` 的“按字数差续接”用例保留，断言不变。

**验收**：`cd packages/echo_speech && flutter test test/streaming_remote_live_transcriber_test.dart`。

**风险/回滚**：服务端真改写了前缀时，旧字保留、新字续接，可能语义重复但不会逐字复读；产品可接受。回滚单行。

### C2 引导后实时字幕仍默认关闭

**根因**：引导完成只写 `onboardingDone` 并启动监听（`onboarding_page.dart:41-48`）；`liveAsrOptionId` 仍 null，`resolveLiveTranscriber` 在 `recording_engine.dart:160-170` 直接返回 null。引导页其实已展示 `_LiveAsrSection`（`model_setup_panel.dart:62-64`），但它是可选下载，用户可直接点“开始使用”。

**改法（推荐默认 `offline-pseudo`，不新增步骤）**：引导 `_finish` 在 `startListening` 前 await `ensureLiveAsrDefault()`：若已装识别档位且从未做过实时字幕选择，则 `installLiveAsr(kPseudoLiveAsrOptionId)` 写选用。模型页的“选用/删除”照旧。新增一次性配置键 `ConfigKeys.liveAsrChoiceTouched`：用户手动 select/remove 时置 true；迁移只在 touched=false 且 selected=null 且已装档位时补默认，避免删除后又被自动加回。老用户已选流式型号不动；已装模型用户保留原选择；未选过的老用户首次升级补 pseudo。

**测试**：`apps/today_echo/test/onboarding_test.dart` 新增“完成引导后 liveAsrModel=offline-pseudo”“已选流式型号不被覆盖”“删除后重启不再自动补”；`packages/echo_speech/test/sherpa_model_manager_test.dart` 新增迁移用例。

**验收**：`cd apps/today_echo && flutter test test/onboarding_test.dart`；真机新装完成引导，录音时 HUD 出现段末字幕，不再提示“实时字幕未启用”。

**风险/回滚**：默认会多一条“实时字幕”行为，但零下载、可关闭；回滚只停用 `ensureLiveAsrDefault`。视觉上只复用现有 `_LiveAsrSection`/`EchoColors`，不引入绿色或新玻璃层。

---

## 3. B 组专项设计：一份信号，一个增益所有者

**判断用哪份**：Silero VAD 永远吃 **raw**；`AdaptiveLevelNormalizer` 也用 raw 算 RMS、底噪、SNR、调制/过零率。增益绝不回流到 VAD，避免“放大→误判→再放大”的正反馈。

**判定**：`speech = silero(raw) || (snr≥8dB && 非稳态)`。`snr = 20log10(rms/noiseFloor)`；底噪只慢速跟随非语音帧，且对上升设限，防止轻声把底噪抬高。

**落盘用哪份**：`conditioned = clamp(raw * gain)`，`AutoRecorder` 唯一持有；预录缓冲存 conditioned。WAV、片段、离线转写都只认这份。

**推流用哪份**：`AutoRecorder` 把**同一份 conditioned** 推给 `LiveTranscriber`（本地/远程）。`SherpaLiveTranscriber`、`SherpaLiveSegmenter`、`RemoteLiveTranscriber` 全部**不再自带 normalizer**；契约改为“push 接收已条件化 PCM”。B5 因此不需要新增代码，只需测试锁定。

**电平显示**：用 raw 峰值（现状 `_trackLevel(frame)`），不随增益跳动。

**reset 边界**：会话开始 `_resetSession` 全量 reset；**片段关闭后** `_closeSegment` reset 增益与语音估计（保留底噪），使下一段预录从 1 倍开始；`LiveTranscriber.reset` 在 `_startSegment` 清行、清识别器、清下游状态。段内不 reset，靠“快速释放”处理由轻到响。

**参数**：目标 -22 dBFS、最大 +24 dB、SNR 门限 8 dB、稳态判定 60 帧/1 秒、释放 alpha 0.5。全部进 `RecorderConfig`，便于回滚与真机调。

---

## 4. A 组状态机设计

- `stopped`：用户意图为“不听”，或从未启动。桌面无引擎、Android 无前台服务、`listeningFlag=false`。**只有用户 stop / 关闭开关进入**。
- `paused`：引擎仍在、source 未采或不可采，带 `pauseReason` 与“是否可自动重试”。磁盘不足、权限、模型缺失是可重试但需条件的；音频中断是可自动重试的。
- `listening`：source 已挂、VAD 等待人声；flag=true。
- `recording`：source 已挂、片段打开；flag=true。

**用户停止 vs 设备中断**：`stopListening()` 先置 `_active=false`、自增代次，再 detach；source 的迟到 done/error 看到 `_active=false` 直接忽略，因此不会把用户停止改成 paused。设备中断发生在 `_active=true` 时，收片段、释放 source、发 `paused(kAudioInterruptedPausePrefix)`。

**看门狗职责**：桌面控制器负责引擎重建与退避（不再依赖 stopped+stopReason 作为主路径，保留兼容分支）；Android 前台服务内的 handler 负责引擎重建，主 isolate 的 proxy 只负责服务启停与命令/状态转发，**不得因引擎 stopped/paused 停服务**；bootstrap 只根据 `stopped` 写 listening 标记。

---

## 5. C2 产品方案

**推荐：默认 `offline-pseudo`，引导内不新增步骤。** 理由：它零下载、复用已装识别档、段末即出字，符合非技术用户“装完就能用”；流式型号动辄数百 MB，放引导里会显著拉长首次体验。引导页现有 `_LiveAsrSection` 已能让用户主动换，保留即可，只在完成后补默认与一行说明：“实时字幕已启用（段末出字），可在此更换”。

**迁移**：新增 `liveAsrChoiceTouched`。老用户已选型号不动；未选过且已装档位的补 pseudo 一次；用户删除/关闭后置 touched=true，重启不再补。这样既修 C2，又不违背“用户明确关掉”的意图。

---

## 6. 测试与验收计划

**命令（均在包目录内跑）**：
- `cd packages/echo_core && dart test`
- `cd packages/echo_audio && flutter test`
- `cd packages/echo_speech && flutter test`
- `cd apps/today_echo && flutter test`
- `cd apps/today_echo && dart analyze`（0 error；仅允许既有 l10n info）

**基线**：`FIXES.md` 记录的上一轮为 core 213 / audio 53 / app 502；speech 未记录。当前 HEAD 静态 `test/testWidgets` 声明约 1464 个（core 253、audio 57、speech 202、app 600），含参数化后实际 passed 会不同。**本会话只读沙箱无法创建临时目录，测试未能执行**，实施方第一步先跑基线并记录真实数字。

**预计新增**：A 组 14-18 个；B 组 16-20 个；C 组 8-10 个；合计约 40-48 个。全部用临时目录、合成 WAV、fake WebSocket/服务，不碰真实用户目录、钥匙串、真实密钥。

**验收口径**：A 组拔耳机/来电/切麦后自动回 listening；启动中停止不再开麦；托盘与真实相位一致。B 组 -30/-40 dB 远场可录、可字幕、可回放；空调稳态不放大；段边界不削顶。C1 重连不重复；C2 新装与老用户均默认有字幕。

---

## 7. 未知与决策点

1. **Android 14 后台服务重启限制**：paused 后服务内重建可行，但“服务被系统杀死”后的主侧重启可能被拒；需真机确认是否只在回前台时重试。
2. **Silero 对低电平的真实敏感度**：B2 的 SNR 兜底参数需用真实 -30/-40 dB 录音校准，合成 sine 只能证明逻辑。
3. **A2 的 UI 文案**：`paused` 新原因是否显示“正在自动恢复”，需产品/用户拍板；涉及中英 arb。
4. **B 组下游 normalizer 是否彻底删除**：若还有仓库外调用方，保留但默认 `enabled=false`；需主控确认 API 兼容范围。
5. **C1 前缀被服务端改写时的语义**：本方案“旧字保留、只续新字”，可能留下语义重复；若要求“以服务端为准重排”，需产品拍板。
6. **C2 老用户自动补默认**是否可接受：建议补，但需用户确认“删除后不再自动补”的边界。

**未修改仓库任何文件，未执行 commit/push/merge，未触碰用户数据目录与密钥。**