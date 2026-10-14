# echo_core

今日回响的核心层：**纯 Dart（不依赖 Flutter）**，包含领域模型、各模块之间的接口
契约、配置，以及平台无关的业务逻辑。平台实现在 echo_audio / echo_speech / echo_data /
echo_summary / echo_platform，app 层（apps/today_echo）负责装配。

## 主要内容

- **契约**（`lib/src/contracts/`）：
  - `audio.dart`：`AudioFrameSource` / `VoiceDetector` / `SegmentWriter`；
  - `platform.dart`：`SleepGuard` / `Notifier` / `PowerState`；
  - `storage.dart`：`RecordingRepository` / `TranscriptRepository` /
    `SummaryRepository` / `SettingsRepository` / `DiskSpace`；
  - `summary.dart`：`SummaryGenerator` / `SummaryPublisher` / `SecretStore`；
  - `control.dart`：`RecorderController` / `PipelineController` / `SummaryController`
    等界面与后台服务之间的控制契约。
- **领域模型**（`lib/src/models/`）：`Recording`、`Utterance` / `SpeakerTurn`、
  `DailySummary`、`AppSettings`，以及模型安装相关（`ModelTier`、`DownloadSource`、
  `EnvironmentReport`、`ModelDownloadSnapshot` 等）。
- **业务逻辑**（平台无关，计时按采样点累计，WAV 喂入结果可复现）：
  - `AutoRecorder`：自动录音状态机（触发防抖 0.5s、预录 5s、静音 5 分钟分段、
    60 分钟无缝切文件、磁盘空间保护）；
  - `PostProcessor`：降噪 → 转写 → 说话人分离 → `assignSpeakers` 句子归属 → 存文字稿；
  - `RetentionCleaner`：保留策略（默认原始 30 天、降噪 90 天，文字稿永久）；
  - `DailySummaryService` / `SummaryScheduler`：每日总结的生成与定时调度（含补跑）。
- **配置**（`lib/src/config/`）：`AppIdentity`（产品身份唯一来源）、
  `RecorderConfig`（录音规则参数）。

## 测试

```bash
dart test   # 本包目录；纯 Dart，不依赖 Flutter
```
