# 录音/App 缺陷修复记录（fix/audit-audio）

## #7（含重复 #2）离麦远了录音文件本身没放大

**修了什么**
- `RecorderConfig` 新增写盘电平配置（均有默认值）：`autoGain=true`、
  `gainTargetDbfs=-22`、`maxGainDb=36`、`noiseGateMarginDb=6`、
  `noiseFloorDbfs=-70`，`copyWith` 同步支持。
- `AutoRecorder` 在 `_onFrame` 里、写盘 / 预录之前调用新增的
  `SpeechGainNormalizer`：只有 VAD 判为人声、且帧 RMS 高出「实测底噪 ×
  噪声门裕量」的帧才按目标 RMS 加增益；增益起音快、释放慢并逐帧平滑，
  峰值 clamp 防削波；底噪帧原样写盘。`_resetSession` 会复位归一化状态。
- `WavSegmentWriter` 文档明确增益由 AutoRecorder 写盘前完成，写盘器只做
  float→PCM16，避免重复增益。
- `RecordingEngine` 继续通过 `RecorderConfig` 默认值获得该行为，生产链路
  （`MicFrameSource → AutoRecorder → WavSegmentWriter`）自动生效。

**测试**
- `packages/echo_audio/test/recording_gain_chain_test.dart`：合成 1s 底噪
  + 1s `-30dB` 语音走完整 AutoRecorder→WavSegmentWriter 链路，读回 WAV
  断言底噪 RMS 不被放大、语音 RMS 进入可听区间且不削波。
- `packages/echo_core/test/recorder_test.dart`：`SpeechGainNormalizer`
  单元断言（底噪原样、-30dB 人声增益 >10 倍收敛到目标区间）。

## #8 开机自动恢复监听后，托盘菜单显示「开始监听」

**修了什么**
- `TrayController` 保存 `RecorderController`，构造时用
  `recorder.current.phase` 做 `_phase` 基线，`init()` 前再对齐一次当前
  状态；之后仍由 status 流更新。
- `app_bootstrap` 记录恢复监听的 Future，在创建托盘前 await 它落定，
  避免「先 unawaited 恢复、后建托盘」丢状态。

**测试**
- `apps/today_echo/test/platform/tray_boot_phase_test.dart`：录音器已
  listening / recording 时创建托盘，断言相位与菜单文案为「停止监听」。

## #9 麦克风被系统掐断后永久停在「已停止」

**修了什么**
- `AutoRecorder` 新增 `RecorderStopReason`（user / sourceDone /
  sourceError）与 `stopReason` getter；输入流 onDone/onError 只有在仍
  监听时记为异常停止，用户 stop 后迟到的回调不会误标。
- `DesktopRecorderController` 看门狗识别 `stopped + 非 user 停止原因`：
  在 `_wantEngine` 仍为 true 时按 `interruptRetryDelays`（默认 1s/2s/5s，
  最后一项封顶）退避重建，并打日志；收到音频帧或用户主动 stop 时清零。
  异常停止窗口内用户点「开始监听」会立即重建，不等退避。

**测试**
- `packages/echo_core/test/recorder_test.dart`：用户 stop→user、
  流结束→sourceDone、流错误→sourceError。
- `apps/today_echo/test/services/desktop_recorder_controller_test.dart`：
  onDone / onError 后停止，随后看门狗重建回 listening；用户主动 stop 后
  不再重建。

## #12 启动中立刻点停止，麦克风仍会稍后打开

**修了什么**
- `AutoRecorder` 增加启动代次与在途 `_starting`：重复 start 复用同一
  Future；stop 自增代次并等待在途 start，start 在 `source.start()` 返回
  后检查代次，已作废则直接关闭刚打开的源、不进入 listening。
- `DesktopRecorderController` 同样增加引擎装配/启动代次与 `_starting`；
  stop 会让引擎侧先作废在途启动，再等启动协程收尾并 teardown，延迟完成
  的 start 不会把引擎重新挂回来。

**测试**
- `apps/today_echo/test/services/desktop_recorder_controller_test.dart`：
  start 延迟 80ms 时 10ms 后 stop，断言控制器/引擎均 stopped、源不再被
  订阅、没有重复 start。

## 验证命令与结果

- `cd packages/echo_core && dart test` → **213 passed**
- `cd packages/echo_audio && flutter test` → **53 passed**
- `cd apps/today_echo && flutter test` → **502 passed**
- `cd apps/today_echo && dart analyze` → 通过；仅 2 条既有 info
  （`lib/l10n/app_localizations.dart` 的 Global*Localizations 弃用提示，
  生成物，与本次改动无关）。`echo_core` / `echo_audio` analyze 均
  0 issue。
- `dart format`：所有改动文件已格式化。

> 环境说明：本会话沙箱禁止 flutter/dart 包装脚本写 SDK cache，测试用
> 等价入口 `flutter_tools.snapshot test` / `dart test` 执行，测试内容与
> `flutter test` 一致。

## 未解决 / 风险

- 增益以 VAD 人声判定为前提：若 VAD 把持续稳态噪声误判为人声，且此前
  从未观测到更低的底噪，仍可能被放大；真实底噪门限依赖 VAD 质量。
- 实时转写消费的是写盘后的归一化帧（与文件内容保持一致）；若后续希望
  转写固定吃原始帧，需要额外拆一条 raw 通道。
- 启动恢复监听现在在桌面托盘创建前 await；若麦克风启动卡住，托盘出现
  会被推迟（原先不阻塞）。当前 `MicFrameSource.start()` 是快速返回，
  风险低。
- 异常自愈默认首次重建在 1s 退避 + 1s 巡检粒度内发生（约 1–2s），
  慢于用户手动点开始。

AUDIO_FIX_DONE
