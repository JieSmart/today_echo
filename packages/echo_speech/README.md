<!-- echo_speech：今日回响的语音层，全部离线推理（sherpa-onnx）。 -->
# echo_speech

今日回响的语音层：基于 [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx) 的
**人声检测（Silero VAD）、离线转写（SenseVoice）、说话人分离（pyannote + CAMPPlus）、
降噪（GTCRN）与模型下载管理**。全部推理在本地完成，音频不出设备。

实现 `echo_core` 的语音契约（`VoiceDetector`、`Transcriber`、`Diarizer`、
`Denoiser`、`ModelManager`）。

## 使用

```dart
final manager = SherpaModelManager(modelsRoot: supportDir/models);
if (!await manager.isReady()) {
  await manager.ensureAll().forEach((p) => showDownloadProgress(p));
}
final paths = manager.paths; // SpeechModelPaths

final transcriber = SenseVoiceTranscriber(paths: paths);
final utterances = await transcriber.transcribe('/path/to/16k.wav');

final turns = await SherpaDiarizer(paths: paths).diarize(wav, numSpeakers: 2);
await GtcrnDenoiser(paths: paths)
    .denoise(inputPath: raw, outputPath: denoised);
```

## 模型

首次运行自动从 sherpa-onnx GitHub release 下载（约 200 MB）到
`<modelsRoot>/<kind>/`，清单见 `lib/src/model_manifest.dart`。

## 测试

```bash
flutter test                    # 全部（含下载真实模型的集成测试，约 200 MB）
flutter test --exclude-tags models   # 只跑纯 Dart 单元测试
```

集成测试需要 macOS（用 `say` + `afconvert` 生成测试语音）。在 `flutter test`
（flutter_tester）下无法自动定位原生库时会回退到 pub cache；也可用环境变量
`SHERPA_ONNX_PATH` 指定（值为 `sherpa_onnx_macos-<版本>/macos`）。
