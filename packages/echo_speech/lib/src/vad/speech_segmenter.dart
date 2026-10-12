/// 用 Silero VAD 把整段 WAV 切成语音片段（供 SenseVoice 分段转写、说话人
/// 分离前处理复用）。返回的每个片段带相对输入开头的起始采样点。
///
/// 注意：本文件的函数要求已在该 isolate 内调用过 `ensureSherpaBindings()`。
library;

import 'dart:typed_data';

import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import 'silero_voice_detector.dart';

/// 一次 VAD 切分的结果：[startSample] 为相对输入开头的采样点下标。
final class SpeechSpan {
  const SpeechSpan({required this.startSample, required this.samples});

  final int startSample;
  final Float32List samples;

  /// 相对开头的结束采样点。
  int get endSample => startSample + samples.length;
}

/// 把 [samples]（16 kHz 单声道，[-1, 1] float）按人声切成若干段。
List<SpeechSpan> splitSpeechSegments(
  Float32List samples, {
  required String vadModelPath,
  double threshold = 0.5,
  double minSilenceDuration = 0.5,
  double minSpeechDuration = 0.25,
  double maxSpeechDuration = 30.0,

  /// 每次喂给 VAD 的原始音频块长（采样点）。
  int feedChunkSamples = 1600,
}) {
  final vad = sherpa.VoiceActivityDetector(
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
  try {
    final spans = <SpeechSpan>[];
    void drain() {
      while (!vad.isEmpty()) {
        final segment = vad.front();
        if (segment.samples.isNotEmpty) {
          spans.add(SpeechSpan(startSample: segment.start, samples: segment.samples));
        }
        vad.pop();
      }
    }

    for (var offset = 0; offset < samples.length; offset += feedChunkSamples) {
      final end = (offset + feedChunkSamples).clamp(0, samples.length);
      vad.acceptWaveform(samples.sublist(offset, end));
      drain();
    }
    vad.flush();
    drain();
    return spans;
  } finally {
    vad.free();
  }
}
