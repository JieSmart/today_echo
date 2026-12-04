# 今日回响 · 三家修复方案对照（2026-12-02）

## 这次交付了什么

同一份 12 条缺陷清单，分别交给 DSH、Claude 出方案；ZCode 也跑了，但线路在模型请求阶段 502，没产出方案（见 `zcode-blocked.md`）。

- DSH 方案：`dsh-plan.md`（250 行）
- Claude 方案：`claude-plan.md`（198 行）
- ZCode：未产出，阻塞证据在 `zcode-blocked.md`

## 先说重要发现：清单里有 5 条已经修了

DSH 和 Claude 都先核对了当前 `main` / `65feac8`，独立得出同一个结论：`0819e0d`（修复录音电平、托盘相位、异停自愈与启动竞态）已经修掉：

| 条目 | 状态 | 证据 |
|---|---|---|
| A3 启动中停止又开麦 | 已修 | `auto_recorder.dart` 的启动代次 + 在途 Future；桌面控制器同代次 |
| A4 托盘相位反 | 已修 | `TrayController` 构造/init 读 `recorder.current`；bootstrap 等恢复落定再建托盘 |
| B1 归档 WAV 不放大 | 已修 | 写盘前 `SpeechGainNormalizer`；`recording_gain_chain_test.dart` 已回归 |
| B5 远程字幕不归一化 | 端到端已覆盖，缺契约测试 | AutoRecorder 推给 Remote 的已是放大帧；两位都建议**不要再加一层 normalizer** |
| A2 的桌面部分 | 已修 | 桌面看门狗已按 `stopReason` 重建 |

所以这份清单不能直接全派给实现；否则会把已修的逻辑再写一遍。

## 真正仍成立的部分

两位方案都收敛到 **8 个点**：

1. **A1**：`_onSourceError` 不释放 source；`MicFrameSource.stop()` 没有 try/finally，错误/停止失败后锁死。
2. **A2 残留**：bootstrap 会把停止写成“不恢复监听”；Android 代理收到 stopped 就停前台服务，没有服务侧自愈。
3. **B2**：VAD 用原始帧判断，远场 -30/-40 dB 整段不录。
4. **B3**：实时字幕的 `StreamingLevelNormalizer` 把轻声当底噪，永远不放大。
5. **B4**：空调/风扇稳态声被当说话，越放越大。
6. **B6**：normalizer 跨片段不复位，下一段开头削顶。
7. **C1**：远程字幕重连后 `_shownCommitted` 被改小，已显示文字重复。
8. **C2**：引导只装识别档，没选实时字幕，`liveAsrOptionId` 为 null，字幕默认关闭。

## 两家共识

- **A 组先修 A1**：不先释放 source，A2 的 Android 重试就是带病重试。A1/A2 同一分支、相邻提交。
- **B 组必须一次设计，不能逐 issue 打补丁**：VAD 判断吃 raw；AutoRecorder 是唯一增益所有者；落盘、本地字幕、远程字幕用同一份 conditioned 帧；下游不再自带 normalizer。
- **B5 不要再加增益**：Remote 拿到的已经是放大帧，再加会二次放大。
- **C1 改成 `_shownCommitted` 只增不减**，补“变短再变长”和“分叉变短”用例。
- **C2 默认 `offline-pseudo`**：零下载、复用已装识别档、段末出字；用一次性配置键迁移，用户手动删除后不再自动补回。

## 两家差异

| 点 | DSH | Claude |
|---|---|---|
| A2 状态语义 | 新增 `kAudioInterruptedPausePrefix`，非用户 source done/error 统一发 paused；Android 服务内重建 | 同样走 paused，但强调把 `RecorderStopReason` 纳入 `RecorderStatus` 契约与跨 isolate 编解码，并补 Android 代理代次 |
| 增益架构 | 新建 `AdaptiveLevelNormalizer`，VAD raw + SNR 候选；增益上限 24 dB、稳态 60 帧熔断 | `SpeechLevelTracker` 做底噪/调制检测；删除 `live_level_normalizer.dart` 及转写器内层归一化；B1 的 `SpeechGainNormalizer` 保留为写盘入口 |
| 段边界 | 片段关闭后 reset 增益但保留底噪；段内快速释放 | `_closeSegment` reset，`_rollOver` 不复位以保持 60 分钟连续段；新会话才全量复位 |
| C2 迁移 | 一次性 `liveAsrChoiceTouched`，只在没选过时补 pseudo | 一次性 `liveAsrDefaultApplied`，条件为 `onboardingDone && installedTier != null && liveAsrSelected == null` |
| 测试预估 | 约 40–48 条 | 约 30 条 |

## ZCode 为什么没有方案

不是 brief 太长，也不是仓库太大。连「只回复 OK」都在约 178 秒后失败：

```text
ZCode Start Plan has no endpoint configured (502: you can retry your request)
```

模型固定 `self/group/glm-5.3-flash`，provider 是 magpie `127.0.0.1:3425`。连续 3 次同错误；按约定没有擅自换模型。需要先补 ZCode 的 Start Plan endpoint，或明确同意换模型，才能重跑。

## 建议下一步

1. 先按 DSH/Claude 共识修 **A1 + A2 残留**，这是“以为在录、其实没录”的根。
2. 再做 **B 组专项**，按 Claude 的“一个 tracker + AutoRecorder 唯一增益”或 DSH 的 `AdaptiveLevelNormalizer` 二选一；不要两份混着上。
3. **C1/C2** 各自独立小提交。
4. ZCode 线路修好后，用同一份 brief 重跑，只补它这一票。

## 文件

- `dsh-plan.md`：DSH 原始方案，含逐条文件行号、测试与验收命令。
- `claude-plan.md`：Claude 原始方案，含 A/B 状态机与 B 组信号链设计。
- `zcode-blocked.md`：ZCode 失败证据与建议。

## 实施状态（2026-12-02 晚）

- A1/A2：已实现并合并，提交 `d7a2409`。
- B 组（增益/VAD/远场/字幕信号链）：已实现并合并，提交 `7b5a06d`。
- 版本更新首次启动说明：已实现并合并，提交 `b34dd3d`；release 说明生成已接入 `.github/workflows/release.yml`。
- 总合并：`68822d2`（本地 main，未 push）。
- 仍未做：C1（远程字幕重连重复）、C2（引导后实时字幕默认关闭）。
- C1/C2：已实现并合并，提交 `8dcff66`；总合并 `383188f`（本地 main，未 push）。
