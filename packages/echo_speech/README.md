<!-- echo_speech：今日回响的语音层，全部离线推理（sherpa-onnx）。 -->
# echo_speech

今日回响的语音层：基于 [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx) 的
**人声检测（Silero VAD）、离线转写（Paraformer / SenseVoice / Qwen3-ASR 三档）、
说话人分离（pyannote + CAM++ / ERes2NetV2）、降噪（GTCRN）与模型下载管理**。
降噪、说话人分离与实时字幕全部本地推理；正式转写优先走用户自部署的远程 ASR 服务（`RemoteTranscriber`），失败回退本地三档。

实现 `echo_core` 的语音契约（`VoiceDetector`、`Transcriber`、`Diarizer`、
`Denoiser`、`ModelManager`）。

## 主要类

- `SherpaModelManager`：模型管理——环境检查（内存 / 空间 / 下载源连通性）、按档
  逐文件下载（断点续传、sha256 校验、原子落盘）、切换档位与清理旧档。
- `TieredTranscriber`：按 `SpeechModelPaths.tier` 选识别模型的转写器（VAD 切段 +
  后台 isolate 计算）；高档支持术语表热词，输出统一转简体。
- `SileroVoiceDetector`：512 采样逐帧 VAD（防抖交给 echo_core 录音状态机）。
- `SherpaDiarizer`：pyannote 分段 + 声纹聚类（低/中档 CAM++，高档 ERes2NetV2）。
- `GtcrnDenoiser`：GTCRN 降噪，30 秒分块处理长音频，避免整段载入内存。
- `DioModelDownloader`：下载网络层（HTTP Range 断点续传、取消、1 字节连通性探测）。
- 原生绑定由 `ensureSherpaBindings()` 自动初始化（每 isolate 一次），无需手动调用。

## 使用

```dart
final manager = SherpaModelManager(modelsRoot: modelsDir, device: deviceProbe);
final report = await manager.checkEnvironment(); // 环境 + 推荐档位
if (!await manager.isReady()) {
  await for (final snap in manager.install(report.recommended)) {
    showDownloadProgress(snap.fraction, snap.bytesPerSecond);
  }
}
final paths = manager.pathsFor(await manager.installedTier()!); // SpeechModelPaths

final utterances = await TieredTranscriber(paths: paths, glossary: terms)
    .transcribe('/path/to/16k.wav');
final turns = await SherpaDiarizer(paths: paths).diarize(wav, numSpeakers: 2);
await GtcrnDenoiser(paths: paths).denoise(inputPath: raw, outputPath: denoised);
```

## 模型

三档清单（逐文件下载，体积即磁盘占用）见 `lib/src/model_manifest.dart`：

| 档位 | 识别模型 | 体积 | 说明 |
|---|---|---|---|
| 低 | Paraformer small + CT-Transformer 补标点 | ≈200 MB | 最快，适合中低端安卓 |
| 中（默认推荐） | SenseVoice（自带标点） | ≈280 MB | 中英混说友好 |
| 高 | Qwen3-ASR 0.6B（术语表热词，繁转简） | ≈1.07 GB | 最准、较慢 |

下载源自动选择：GitHub Release（官方）与 hf-mirror（国内镜像）先探测连通性取最快，
单文件失败自动换源重试。文件下载到 `<modelsRoot>/<path>.part` 续传，校验通过后
rename 落盘；当前档位记录在应用注入的 `ConfigStore`（SQLite 的 `model.tier` 键），未注入时回退 `<modelsRoot>/tier.txt`；安装完成自动清理其他档独有文件。

## 测试

```bash
flutter test   # 全部测试；test/models_integration_test.dart 需要真实模型
```

真实模型集成测试需要 macOS（用 `say` + `afconvert` 生成测试语音），模型下载到包
目录 `.models/`（已 gitignore）；`dart_test.yaml` 为其预留 `models` tag（超时 30 分钟）。
在 `flutter test`（flutter_tester）下无法自动定位原生库时会回退到 pub cache；也可用
环境变量 `SHERPA_ONNX_PATH` 指定（值为 `sherpa_onnx_macos-<版本>/macos`）。
