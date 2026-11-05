/// 流式断句：把逐帧喂入的采样按「语音开始 → 语音结束」切成段，供伪流式
/// 实时字幕（PseudoLiveTranscriber）在段末送离线识别。
///
/// 真实现基于 sherpa VoiceActivityDetector（Silero v5），喂入前做流式电平
/// 归一化（与 SherpaLiveTranscriber 同口径）；测试可注入纯 Dart fake。
library;

import 'dart:typed_data';

import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import '../native_init.dart';
import '../vad/silero_voice_detector.dart' show SileroVoiceDetector;
import 'live_level_normalizer.dart';

/// 一个完成的语音段：[startSample] 为相对「上次 reset 以来喂入的流」的起始
/// 采样点，[samples] 为该段采样（16 kHz，已经过电平归一化）。
final class CompletedSpan {
  const CompletedSpan({required this.startSample, required this.samples});

  final int startSample;
  final Float32List samples;

  /// 相对开头的结束采样点。
  int get endSample => startSample + samples.length;
}

/// 流式断句器端口。
abstract interface class LiveSegmenter {
  /// 喂入一帧（16 kHz，长度任意），返回该帧内完成的语音段（通常为空）。
  List<CompletedSpan> push(Float32List frame);

  /// 新片段开始：清空内部缓冲与 VAD 状态；未收尾的语音直接丢弃，不产出段。
  void reset();

  /// 释放原生资源。
  void dispose();
}

/// 基于 sherpa VoiceActivityDetector（Silero v5）的流式断句器。
///
/// 语音段在「静音达到 [minSilenceDuration]」或「时长超过 [maxSpeechDuration]
/// 强制切」时产出；段采样是归一化后的音频，可直接送离线识别。
final class SherpaLiveSegmenter implements LiveSegmenter {
  SherpaLiveSegmenter({
    required String vadModelPath,
    this.threshold = 0.5,
    this.minSilenceDuration = 0.5,
    this.minSpeechDuration = 0.25,
    this.maxSpeechDuration = 30.0,
  }) : _normalizer = StreamingLevelNormalizer() {
    ensureSherpaBindings();
    _vad = sherpa.VoiceActivityDetector(
      config: sherpa.VadModelConfig(
        sileroVad: sherpa.SileroVadModelConfig(
          model: vadModelPath,
          threshold: threshold,
          minSilenceDuration: minSilenceDuration,
          minSpeechDuration: minSpeechDuration,
          windowSize: SileroVoiceDetector.kFrameSize,
          maxSpeechDuration: maxSpeechDuration,
        ),
        sampleRate: SileroVoiceDetector.kSampleRate,
        numThreads: 1,
        debug: false,
      ),
      // 完成的段会被立刻取走，缓冲只需容纳一个语音段。
      bufferSizeInSeconds: maxSpeechDuration * 2,
    );
  }

  final double threshold;
  final double minSilenceDuration;
  final double minSpeechDuration;

  /// 超过该秒数的语音段由 VAD 强制切段。
  final double maxSpeechDuration;

  late final sherpa.VoiceActivityDetector _vad;
  final StreamingLevelNormalizer _normalizer;

  @override
  List<CompletedSpan> push(Float32List frame) {
    // 与实时字幕同口径：喂入前做流式电平归一化（低增益麦克风输入的识别
    // 明显受益；段采样即归一化后的音频）。
    _vad.acceptWaveform(_normalizer.process(frame));
    final spans = <CompletedSpan>[];
    while (!_vad.isEmpty()) {
      final segment = _vad.front();
      if (segment.samples.isNotEmpty) {
        spans.add(CompletedSpan(startSample: segment.start, samples: segment.samples));
      }
      _vad.pop();
    }
    return spans;
  }

  @override
  void reset() => _vad.reset();

  @override
  void dispose() => _vad.free();
}
