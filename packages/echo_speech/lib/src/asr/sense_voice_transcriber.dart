/// SenseVoice 离线转写实现：整段 WAV 先经 Silero VAD 切分，再逐段送
/// OfflineRecognizer，得到带相对文件开头时间戳的句子。识别与 VAD 计算
/// 全部放在后台 isolate，主 isolate 不卡 UI。
library;

import 'dart:isolate';
import 'dart:typed_data';

import 'package:echo_core/echo_core.dart' show Transcriber, Utterance;
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import '../model_manifest.dart';
import '../native_init.dart';
import '../vad/silero_voice_detector.dart';
import '../vad/speech_segmenter.dart';
import 'utterance_builder.dart';

/// SenseVoice（zh-en-ja-ko-yue，int8，自带标点）转写器。
final class SenseVoiceTranscriber implements Transcriber {
  SenseVoiceTranscriber({
    required this.paths,
    this.language = '',
    this.useInverseTextNormalization = true,
    this.numThreads = 2,
    this.maxSpeechDuration = 30.0,
  });

  /// 模型路径。
  final SpeechModelPaths paths;

  /// 空串表示自动检测语种；也可指定 'zh'、'en' 等。
  final String language;

  /// 逆文本正则化（数字/日期转写为阿拉伯数字等）。
  final bool useInverseTextNormalization;

  final int numThreads;

  /// VAD 最大语音段长（秒）。SenseVoice 离线模型单段可到 30 s。
  final double maxSpeechDuration;

  @override
  Future<List<Utterance>> transcribe(String wavPath) {
    return Isolate.run(() => _transcribeSync(wavPath));
  }

  List<Utterance> _transcribeSync(String wavPath) {
    ensureSherpaBindings();
    final wave = sherpa.readWave(wavPath);
    if (wave.sampleRate != SileroVoiceDetector.kSampleRate) {
      throw ArgumentError('只支持 16 kHz WAV，实际 ${wave.sampleRate} Hz：$wavPath');
    }
    final spans = splitSpeechSegments(
      wave.samples,
      vadModelPath: paths.vadModel,
      maxSpeechDuration: maxSpeechDuration,
    );

    final recognizer = sherpa.OfflineRecognizer(
      sherpa.OfflineRecognizerConfig(
        model: sherpa.OfflineModelConfig(
          tokens: paths.asrTokens,
          senseVoice: sherpa.OfflineSenseVoiceModelConfig(
            model: paths.asrModel,
            language: language,
            useInverseTextNormalization: useInverseTextNormalization,
          ),
          numThreads: numThreads,
          debug: false,
          provider: 'cpu',
        ),
      ),
    );
    final recognized = <RecognizedSpan>[];
    try {
      for (final span in spans) {
        final stream = recognizer.createStream();
        stream.acceptWaveform(samples: span.samples, sampleRate: SileroVoiceDetector.kSampleRate);
        recognizer.decode(stream);
        final result = recognizer.getResult(stream);
        recognized.add(
          RecognizedSpan(
            startSample: span.startSample,
            sampleCount: span.samples.length,
            text: result.text,
          ),
        );
        stream.free();
      }
    } finally {
      recognizer.free();
    }
    return buildUtterances(recognized);
  }
}

/// 供测试与上层诊断使用：读取 WAV 并返回其采样率。
({int sampleRate, Float32List samples}) readWaveInfo(String wavPath) {
  ensureSherpaBindings();
  final wave = sherpa.readWave(wavPath);
  return (sampleRate: wave.sampleRate, samples: wave.samples);
}
