/// Silero VAD 封装：按 512 采样逐帧判断是否有人声，供录音引擎做触发与静音判定。
///
/// 防抖交给 echo_core 录音状态机，这里只做底层逐帧检测。
/// minSilenceDuration 取较小值：Silero 在语音结束后会持续报「有人声」直到静音累计到该值，
/// 若它接近 echo_core 的 0.5 秒触发防抖，短促声响（咳嗽、关门）就会误触发录音。
library;

import 'dart:typed_data';

import 'package:echo_core/echo_core.dart' show EchoLog, VoiceDetector, echoLog;
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import '../native_init.dart';

/// Silero VAD（sherpa_onnx VoiceActivityDetector）。
final class SileroVoiceDetector implements VoiceDetector {
  /// [modelPath] 指向 silero_vad.onnx。
  SileroVoiceDetector({
    required String modelPath,
    this.threshold = 0.5,
    this.minSilenceDuration = 0.2,
    this.minSpeechDuration = 0.25,
    this.maxSpeechDuration = 20.0,
    int numThreads = 1,
  }) {
    ensureSherpaBindings();
    _detector = sherpa.VoiceActivityDetector(
      config: sherpa.VadModelConfig(
        sileroVad: sherpa.SileroVadModelConfig(
          model: modelPath,
          threshold: threshold,
          minSilenceDuration: minSilenceDuration,
          minSpeechDuration: minSpeechDuration,
          windowSize: kFrameSize,
          maxSpeechDuration: maxSpeechDuration,
        ),
        sampleRate: kSampleRate,
        numThreads: numThreads,
        debug: false,
      ),
      // 检测到的语音段会被及时 pop 掉，缓冲只需容纳一个语音段。
      bufferSizeInSeconds: maxSpeechDuration * 2,
    );
    echoLog(
      '语音',
      'VAD 就绪（阈值 $threshold，最短静音 ${minSilenceDuration}s，'
          '最长语音段 ${maxSpeechDuration}s）',
    );
  }

  /// Silero VAD 的固定帧长（16 kHz 下 32 ms）。
  static const int kFrameSize = 512;

  /// 模型要求的采样率。
  static const int kSampleRate = 16000;

  late final sherpa.VoiceActivityDetector _detector;

  final double threshold;
  final double minSilenceDuration;
  final double minSpeechDuration;
  final double maxSpeechDuration;

  @override
  int get frameSize => kFrameSize;

  @override
  bool isSpeech(Float32List frame) {
    if (frame.length != kFrameSize) {
      throw ArgumentError.value(frame.length, 'frame.length', '必须等于 frameSize（$kFrameSize）');
    }
    _detector.acceptWaveform(frame);
    final detected = _detector.isDetected();
    // 及时取走已完成的语音段，防止内部缓冲无限增长。
    while (!_detector.isEmpty()) {
      _detector.pop();
    }
    return detected;
  }

  @override
  void reset() {
    _detector.reset();
    EchoLog.debug('语音', 'VAD 状态已重置');
  }

  @override
  void dispose() {
    _detector.free();
    EchoLog.debug('语音', 'VAD 已释放');
  }
}
