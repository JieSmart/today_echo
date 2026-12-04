# 方案选型结论（2026-12-02）

## 选谁

**主方案用 DSH，Claude 只取两个补充点，ZCode 这轮不参与选型（线路 502，没有产出）。**

## 为什么选 DSH

1. **先核对再设计**：DSH 和 Claude 都发现 5 条已在 `0819e0d` 修掉，但 DSH 把“已修/部分修/仍成立”写成表，逐条给文件行号，后续不容易把已修逻辑再写一遍。
2. **B 组设计更稳**：DSH 坚持 VAD 永远吃 raw，另用 SNR/非稳态做候选判断；Claude 的 `SpeechDetectGain` 把放大后的帧送进 VAD，虽然实现简单，但和 B4「稳态噪声被放大」存在冲突风险，容易把噪声重新推成语音。
3. **A 组状态机更完整**：DSH 明确 `stopped` 只代表用户意图，设备中断统一走 `paused`；桌面/Android 看门狗职责、bootstrap 写标记的边界都写清了。
4. **交付物更整齐**：DSH 251 行结构完整；Claude 文档有重复的 §5–§7，还有一行破损文本 `eError)`，作为施工图不够干净。

## Claude 值得吸收的两点

- **A1 的实现细节**：`_onSourceDone` / `_onSourceError` 都先 `await _detachSource()`，以及 `MicFrameSource.stop()` 的 `try/finally` 复位，写得比 DSH 更贴代码。
- **A2 的契约风险**：Claude 明确指出 `RecorderStatus.stopReason` 是公开契约变更，并提醒 Android 代理要补 `_generation`；这两点应写进 DSH 方案的实施注意项。

## 两份方案共同的坑

- 两份都把「-40 dB 相对衰减」和「-40 dBFS」混着说，数字不能直接当阈值用。B2/B3/B4 的阈值必须用真实远场语音、空调/风扇录音重新标定；合成 sine 只能验证逻辑。
- B5 不要给 Remote 再加 normalizer：AutoRecorder 推下去的已经是放大帧，再加会二次放大。两份在这点上一致。

## 推荐施工顺序

1. **A1**（释放 source + stop 幂等）→ **A2 残留**（paused 语义、bootstrap 标记、Android 服务内自愈）。
2. **B 专项**：先在 `echo_core` 落统一归一化器，再接 AutoRecorder，最后删转写器内层归一化；中间不要单独上线。
3. **C1**：`_shownCommitted` 只增不减。
4. **C2**：引导完成默认 `offline-pseudo`，用一次性标记迁移，用户手动删除后不再补。
5. ZCode 等 Start Plan endpoint 修好后再补一票；修好前不阻塞。

## 结论

DSH 做主方案，Claude 补 A1/A2 细节，ZCode 暂缺。下一步按这个合并版派实现，先做 A1/A2，不要一上来铺 B 组。
