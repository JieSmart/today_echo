/// 流式断句：把逐帧喂入的采样按「语音开始 → 语音结束」切成段，供伪流式
/// 实时字幕（PseudoLiveTranscriber）在段末送离线识别。
///
/// 真实现基于 sherpa VoiceActivityDetector（Silero v5），喂入的是 AutoRecorder
/// 已条件化的 PCM（唯一增益所有者），这里不再归一化；测试可注入纯 Dart fake。
library;

import 'dart:typed_data';

import 'package:echo_core/echo_core.dart' show EchoLog, echoLog;
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import '../native_init.dart';
import '../vad/silero_voice_detector.dart' show SileroVoiceDetector;

/// 一个完成的语音段：[startSample] 为相对「上次 reset 以来喂入的流」的起始
/// 采样点，[samples] 为该段采样（16 kHz，已由 AutoRecorder 条件化）。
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
  }) {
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
    echoLog(
      '语音',
      '流式断句器就绪（静音 ${minSilenceDuration}s 断句，'
          '最长语音段 ${maxSpeechDuration}s）',
    );
  }

  final double threshold;
  final double minSilenceDuration;
  final double minSpeechDuration;

  /// 超过该秒数的语音段由 VAD 强制切段。
  final double maxSpeechDuration;

  late final sherpa.VoiceActivityDetector _vad;

  @override
  List<CompletedSpan> push(Float32List frame) {
    // 契约：frame 已由 AutoRecorder 条件化，这里不再二次归一化。
    _vad.acceptWaveform(frame);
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
  void reset() {
    _vad.reset();
    EchoLog.debug('语音', '流式断句器状态已重置');
  }

  @override
  void dispose() {
    _vad.free();
    echoLog('语音', '流式断句器已释放');
  }
}
