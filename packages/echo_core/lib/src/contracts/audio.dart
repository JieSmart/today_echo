/// 音频输入与录音输出的契约。
///
/// 录音引擎只依赖这些接口：真实麦克风（echo_audio）与 WAV 文件（测试/验收）可以互换，
/// 人声检测（echo_speech 的 Silero VAD）也可以换成测试替身。
library;

import 'dart:typed_data';

import 'control.dart' show LiveUtterance;

/// 可替换的音频输入源。输出 16 kHz 单声道、取值 [-1, 1] 的 float 采样流。
///
/// 每个事件的长度不固定；消费方自行按需切帧。流结束表示输入源停止（如 WAV 读完）。
abstract interface class AudioFrameSource {
  /// 采样率，固定为 16000。
  int get sampleRate;

  /// 开始采集并返回采样流。重复调用前须先 [stop]。
  Future<Stream<Float32List>> start();

  /// 停止采集，采样流随之结束。
  Future<void> stop();
}

/// 人声检测器（VAD）。按固定帧长逐帧判断当前是否有人声。
abstract interface class VoiceDetector {
  /// 每次 [isSpeech] 需要的采样点数（Silero VAD 为 512）。
  int get frameSize;

  /// 送入恰好 [frameSize] 个采样，返回这一帧是否处于人声中。
  bool isSpeech(Float32List frame);

  /// 清空内部状态（开始新一段录音时调用）。
  void reset();

  /// 释放原生资源。
  void dispose();
}

/// 录制中的实时转写器（流式 ASR 端口）。
///
/// 由 AutoRecorder 在每次写盘后喂入恰好写入文件的帧（含片段开头的预录帧），
/// 保证实时字幕与落盘内容一致。识别有进展时通过 [lines] 发出当前片段的
/// 全部行（已定稿行 + 末尾一条 partial 行）；[reset] 在新片段开始时调用。
abstract interface class LiveTranscriber {
  /// 实时转写行流：每次文本有变化发出当前全部行；reset 时发出空表。
  Stream<List<LiveUtterance>> get lines;

  /// 喂入一帧已写入当前片段的采样（长度任意，16 kHz）。
  void push(Float32List frame);

  /// 新片段开始：清空行、复位识别状态（保持原生资源，可继续使用）。
  void reset();

  /// 释放原生资源；[lines] 流随之关闭。
  void dispose();
}

/// 录音片段的写盘器：边录边写，关闭时补全文件头。
abstract interface class SegmentWriter {
  /// 打开一个新文件，返回其绝对路径。
  Future<String> open(String recordingId);

  /// 追加采样（已在 open 之后）。
  Future<void> write(Float32List samples);

  /// 把文件截断到只保留前 [keepSamples] 个采样（用于裁掉尾部多余静音），然后关闭。
  Future<void> closeAndTruncate(int keepSamples);
}
