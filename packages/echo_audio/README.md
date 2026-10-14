# echo_audio

今日回响的音频层：麦克风采集、WAV 文件输入源、录音片段边录边写盘。

实现 echo_core 的 `AudioFrameSource`（真实麦克风与 WAV 文件可互换，测试 / 自动化
验收用 WAV 喂入）与 `SegmentWriter` 契约。

## 主要类

- `MicFrameSource`：真实麦克风（record 插件），输出 16 kHz 单声道 float 采样流；
  Android 用 voiceRecognition 音源并关闭 AGC / 回声消除 / 降噪（由离线流水线负责）。
- `Pcm16Decoder`：小端 PCM16 字节流 → float 采样，跨事件拼接奇数字节。
- `WavFileFrameSource`：把 16 kHz 单声道 WAV 按固定块推成采样流（支持 PCM16 /
  float32，多声道自动降混；非 16 kHz 在 `start` 抛错，不做重采样），
  `realtime` 模式按真实时间节奏推送。
- `WavSegmentWriter`：边录边写 WAV（PCM16 / 16 kHz / 单声道），落盘在
  `<root>/raw/YYYY-MM-DD/<recordingId>.wav`；`closeAndTruncate` 尾部截断。
- `repairWav`：修复异常退出遗留的 WAV 头（按实际文件长度回填 RIFF/data 大小）。
- `readMonoWav` / `readMonoFloat`：读 WAV 为单声道 float（wav_io 支持的位深均可，
  多声道自动降混）。

## 使用

```dart
final source = WavFileFrameSource('/path/to/16k.wav'); // 或 MicFrameSource()
await for (final chunk in await source.start()) {
  // chunk: Float32List，16 kHz 单声道 [-1, 1]
}
```

## 测试

```bash
flutter test   # 本包目录（Flutter 包）
```
