# echo_acceptance — 今日回响端到端验收测试

用**真实组件**（Silero VAD、GTCRN 降噪、SenseVoice 转写、pyannote 说话人分离、
drift + SQLite、OpenAI 兼容总结生成器）搭出完整流水线，以 WAV 文件喂入，自动验证
产品需求；语音素材用 macOS `say`（Tingting / Grandpa 双音色）在测试运行时合成。

## 运行

```bash
# 依赖：Flutter 3.47+、macOS（say/afconvert）、包目录 .models 软链接指向模型缓存
cd packages/echo_acceptance
flutter test          # 全部验收用例（tag: acceptance）
```

模型通过包目录的 `.models` 软链接访问（已 gitignore，不进仓库）；大 WAV 素材只在
运行时生成于系统临时目录。

## 用例与需求对应

| 测试文件 | 需求 |
|---|---|
| `test/recording_acceptance_test.dart` | 1. 底噪 10 分钟 → 0 片段；2. 一次说话 → 恰好 1 个片段（≈5s 预录 + 人声 + ≈10s 尾部，startedAt 正确，wav 包可读回）；3. 间隔 3 分钟 → 1 片段 / 间隔 6 分钟 → 2 片段；4. ≤0.3s 短促声音不触发（**当前 skip，见下**）；10. 半成品 WAV 经 `repairWav` 修复后可读、样本数正确 |
| `test/pipeline_acceptance_test.dart` | 5. PostProcessor 全链路（降噪文件存在且时长一致、文字稿宽松命中关键词、状态 completed、「转写用原始文件」以诱饵文件间接验证；真实录音片段场景**当前 skip，见下**）；6. 双人对话 → 2 个从 1 开始的说话人编号；11. 1 分钟音频整条后处理 RTF < 0.5（实测 ≈0.08） |
| `test/data_acceptance_test.dart` | 7. 全文检索：2 字词（LIKE 回退）与 ≥3 字词（FTS5 trigram）都命中；8. 每日总结：请求体只有文字 + 术语表 + `[HH:mm:ss] 说话人 N：` 行、不含文件路径/.wav；markdown 落 `summaries/YYYY-MM-DD.md`、DB 有总结；空的一天不发请求；9. 保留策略：31 天删原始留降噪、91 天降噪也删、文字稿永久保留 |

## 已知集成问题（对应 skip 的用例）

1. **录音片段文件不被 sherpa-onnx 读取**（需求 5 的「真实片段」用例 skip）：
   `echo_audio` 的 `WavSegmentWriter` 写出 WAVE_FORMAT_EXTENSIBLE（fmt 块 40 字节）
   WAV，`echo_speech` 经 sherpa-onnx `readWave` 读取时静默得到 0 Hz 空采样，降噪与
   转写全部失败。建议修法：`echo_audio` 的 `_echoWavFormat()` 去掉 `channelMask` 并
   让 wav_io 写经典 fmt=16 头；或 `echo_speech` 换用支持 extensible 的读取实现。
   修复后取消 skip 即可回归。
2. **短促声音误触发录音**（需求 4 用例 skip）：`SileroVoiceDetector.isSpeech` 是段式
   语义——语音结束后、静音累计到 `minSilenceDuration`（默认 0.5s）之前持续返回
   true，0.3s 的短促声音实际产生约 0.58s 连续「人声帧」，超过 `echo_core`
   AutoRecorder 的 0.5s 触发防抖。建议修法：`echo_speech` 提供瞬时帧级检测
   （或把默认 `minSilenceDuration` 降到 <0.2s），或 `echo_core` 把防抖调到明显大于
   VAD 拖尾。

## 测试设施（lib/src）

- `acceptance_harness.dart`：模型路径、真实组件工厂、内存 drift 库与仓储装配、
  `runRecording`（WAV → AutoRecorder 全流程）、句子素材常量；
- `audio_timeline_clock.dart`：音频时间轴虚拟时钟（在逐帧 VAD 调用处推进，
  使 startedAt 断言精确到帧）；
- `speech_material.dart`：`say`/`afconvert` 语音合成、底噪/静音拼接、
  经典 fmt=16 WAV 写盘（`wav` 包）；
- `fake_llm_server.dart`：本地 OpenAI 兼容 `/chat/completions` 假服务器（记录请求）；
- `io_adapters.dart`：文件写入/删除的真实实现与通知/磁盘空间替身。

除被测行为与上述替身（磁盘空间、通知、LLM 服务器）外，测试不使用任何假件。
