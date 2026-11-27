/// 按质量档位离线转写：整段 WAV 先经 Silero VAD 切分，再逐段送对应档位的识别模型，
/// 得到带相对文件开头时间戳的句子。计算放在后台 isolate，主 isolate 不卡 UI。
///
/// - 低：Paraformer small（无标点）+ CT-Transformer 标点模型补标点；
/// - 中：SenseVoice（自带标点与逆文本正则化）；
/// - 高：Qwen3-ASR 0.6B（自带标点，支持术语表热词；输出统一转为简体）；
/// - max：Qwen3-ASR 1.7B 官方导出（与高档同构、目录不同，同样保留热词、繁转简）。
library;

import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:echo_core/echo_core.dart' show ModelTier, Transcriber, Utterance, echoLog;
import 'package:path/path.dart' as p;
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import '../model_manifest.dart';
import '../native_init.dart';
import '../vad/silero_voice_detector.dart';
import '../vad/speech_segmenter.dart';
import 'level_normalizer.dart';
import 'result_text.dart';
import 'traditional_to_simplified.dart';
import 'utterance_builder.dart';
import 'vad_coverage.dart';
import 'whole_audio_fallback.dart';

/// 根据 [SpeechModelPaths.tier] 选择识别模型的转写器。
final class TieredTranscriber implements Transcriber {
  TieredTranscriber({
    required this.paths,
    this.glossary = const [],
    this.numThreads = 2,
    this.maxSpeechDuration = 30.0,
  });

  final SpeechModelPaths paths;

  /// 术语表；只有高档模型会用到（作为热词）。
  final List<String> glossary;

  final int numThreads;

  /// VAD 最大语音段长（秒）。
  final double maxSpeechDuration;

  @override
  Future<List<Utterance>> transcribe(String wavPath) async {
    // 文件缺失时 sherpa 的 readWave 会静默失败（采样率读成 0），错误面变成
    // 「只支持 16 kHz WAV，实际 0 Hz」；在这里先给出可行动的原因。
    // async 包装让缺失错误走 Future 通道（契约返回 Future，调用方统一 await 捕获）。
    if (!File(wavPath).existsSync()) {
      throw StateError('音频文件不存在，无法转写：$wavPath（可能已被清理或数据目录已变更）');
    }
    final paths = this.paths;
    final glossary = List<String>.of(this.glossary);
    final numThreads = this.numThreads;
    final maxSpeech = maxSpeechDuration;
    return Isolate.run(() => _transcribeSync(wavPath, paths, glossary, numThreads, maxSpeech));
  }
}

List<Utterance> _transcribeSync(
  String wavPath,
  SpeechModelPaths paths,
  List<String> glossary,
  int numThreads,
  double maxSpeechDuration,
) {
  ensureSherpaBindings();
  final watch = Stopwatch()..start();
  final wave = sherpa.readWave(wavPath);
  if (wave.sampleRate != SileroVoiceDetector.kSampleRate) {
    throw ArgumentError('只支持 16 kHz WAV，实际 ${wave.sampleRate} Hz：$wavPath');
  }
  // 降噪后的文件电平被压低 8–13 dB，VAD 与 Qwen3-ASR 都会因此退化；
  // 按典型语音响度拉回工作电平后再切段、识别。
  final samples = normalizeLevel(wave.samples);
  var spans = splitSpeechSegments(
    samples,
    vadModelPath: paths.vadModel,
    maxSpeechDuration: maxSpeechDuration,
  );
  final quality = evaluateVadSplit(samples, spans);
  echoLog(
    '语音',
    'VAD 切分：${quality.spanCount} 段，'
        '语音覆盖率 ${(quality.coverage * 100).toStringAsFixed(1)}%'
        '（总时长 ${(samples.length / SileroVoiceDetector.kSampleRate).toStringAsFixed(1)}s）',
  );
  if (quality.needsFallback) {
    // 回退：VAD 切不出段或覆盖率明显不足时，绕过 VAD 按固定时长分块直接
    // 识别，避免静默产出空稿或只言片语（工单 #1 的 5:39 只转一句即此症）。
    echoLog(
      '语音',
      'VAD 切分质量不足（${quality.spanCount == 0 ? '0 段' : '覆盖率过低'}），'
          '回退整段分块识别（每块 ${maxSpeechDuration.toStringAsFixed(0)}s）',
    );
    spans = [
      for (final chunk in chunkWholeAudio(samples, chunkSeconds: maxSpeechDuration))
        SpeechSpan(startSample: chunk.startSample, samples: chunk.samples),
    ];
  }

  final recognizer = sherpa.OfflineRecognizer(
    sherpa.OfflineRecognizerConfig(model: recognizerModelConfig(paths, glossary, numThreads)),
  );
  echoLog(
    '语音',
    '转写引擎就绪（档位 ${paths.tier.name}，'
        '模型加载 ${(watch.elapsedMilliseconds / 1000).toStringAsFixed(1)}s）',
  );
  sherpa.OfflinePunctuation? punctuation;
  if (paths.tier == ModelTier.low) {
    punctuation = sherpa.OfflinePunctuation(
      config: sherpa.OfflinePunctuationConfig(
        model: sherpa.OfflinePunctuationModelConfig(
          ctTransformer: p.join(paths.punctuationDir, 'model.int8.onnx'),
          numThreads: 1,
          debug: false,
        ),
      ),
    );
  }
  final recognized = <RecognizedSpan>[];
  try {
    for (final span in spans) {
      final stream = recognizer.createStream();
      stream.acceptWaveform(samples: span.samples, sampleRate: SileroVoiceDetector.kSampleRate);
      recognizer.decode(stream);
      final raw = offlineResultText(recognizer, stream);
      stream.free();
      recognized.add(
        RecognizedSpan(
          startSample: span.startSample,
          sampleCount: span.samples.length,
          text: postProcessText(raw, paths.tier, punctuation?.addPunct),
        ),
      );
    }
  } finally {
    recognizer.free();
    punctuation?.free();
  }
  return buildUtterances(recognized);
}

/// 读取一段的识别文本：`getResult` 在模型输出含控制字符时解析 JSON 失败，
/// 此时从异常里取出原始 JSON 抢救文本，避免整段转写因此抛错。
/// 供 [TieredTranscriber] 与伪流式实时字幕等离线识别入口共用。
String offlineResultText(sherpa.OfflineRecognizer recognizer, sherpa.OfflineStream stream) {
  try {
    return recognizer.getResult(stream).text;
  } on FormatException catch (error) {
    final recovered = textFromMalformedResult(error);
    if (recovered == null) rethrow;
    echoLog('语音', '识别结果解析失败，已从原始输出抢救文本（${recovered.length} 字）');
    return recovered;
  }
}

/// Qwen3-ASR 的离线识别模型配置：高档 0.6B 与 max 档 1.7B 完全同构（目录不同、
/// 形态一致），供 [recognizerModelConfig] 与伪流式实时字幕（PseudoLiveTranscriber）
/// 等其它离线识别入口复用，避免复制粘贴。
sherpa.OfflineModelConfig qwen3AsrModelConfig({
  required String dir,
  required List<String> glossary,
  required int numThreads,
}) {
  return sherpa.OfflineModelConfig(
    tokens: '',
    qwen3Asr: sherpa.OfflineQwen3AsrModelConfig(
      convFrontend: p.join(dir, 'conv_frontend.onnx'),
      encoder: p.join(dir, 'encoder.int8.onnx'),
      decoder: p.join(dir, 'decoder.int8.onnx'),
      tokenizer: p.join(dir, 'tokenizer'),
      hotwords: hotwordsFrom(glossary),
      // 输出上限受 maxTotalLen 制约（decoder KV 缓存按它静态分配，不能调大）；
      // 默认 128 在密集长句上可能提前截断，512 与默认 maxTotalLen 512 匹配。
      maxNewTokens: 512,
    ),
    // LLM 解码较重，多给线程。
    numThreads: numThreads < 4 ? 4 : numThreads,
    debug: false,
  );
}

/// 各档的识别模型配置。
sherpa.OfflineModelConfig recognizerModelConfig(
  SpeechModelPaths paths,
  List<String> glossary,
  int numThreads,
) {
  final dir = paths.asrDir;
  return switch (paths.tier) {
    ModelTier.low => sherpa.OfflineModelConfig(
      tokens: p.join(dir, 'tokens.txt'),
      paraformer: sherpa.OfflineParaformerModelConfig(model: p.join(dir, 'model.int8.onnx')),
      numThreads: numThreads,
      debug: false,
    ),
    ModelTier.medium => sherpa.OfflineModelConfig(
      tokens: p.join(dir, 'tokens.txt'),
      senseVoice: sherpa.OfflineSenseVoiceModelConfig(
        model: p.join(dir, 'model.int8.onnx'),
        language: 'zh',
        useInverseTextNormalization: true,
      ),
      numThreads: numThreads,
      debug: false,
    ),
    // 高档 0.6B 与 max 档 1.7B 共用同一形态（见 qwen3AsrModelConfig）。
    ModelTier.high ||
    ModelTier.max => qwen3AsrModelConfig(dir: dir, glossary: glossary, numThreads: numThreads),
  };
}

/// Qwen3-ASR 热词格式：英文逗号分隔；术语里的逗号会破坏格式，替换为空格。
String hotwordsFrom(List<String> glossary) => glossary
    .map((t) => t.replaceAll(',', ' ').replaceAll('，', ' ').trim())
    .where((t) => t.isNotEmpty)
    .join(',');

/// 识别结果的后处理：低档补标点，高档与 max 档繁转简。
String postProcessText(String raw, ModelTier tier, String Function(String)? addPunct) {
  final text = raw.trim();
  if (text.isEmpty) return text;
  return switch (tier) {
    ModelTier.low => addPunct == null ? text : addPunct(text),
    ModelTier.medium => text,
    ModelTier.high || ModelTier.max => toSimplified(text),
  };
}

/// 供测试与上层诊断使用：读取 WAV 并返回其采样率。
({int sampleRate, Float32List samples}) readWaveInfo(String wavPath) {
  ensureSherpaBindings();
  final wave = sherpa.readWave(wavPath);
  return (sampleRate: wave.sampleRate, samples: wave.samples);
}
