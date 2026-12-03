/// 按质量档位离线转写：整段 WAV 先经 Silero VAD 切分，再逐段送对应档位的识别模型，
/// 得到带相对文件开头时间戳的句子。计算放在后台 isolate，主 isolate 不卡 UI。
///
/// - 低：Paraformer small（无标点）+ CT-Transformer 标点模型补标点；
/// - 中：SenseVoice（自带标点与逆文本正则化）；
/// - 高：Qwen3-ASR 0.6B（自带标点，支持术语表热词；输出统一转为简体）；
/// - max：Qwen3-ASR 1.7B 官方导出（与高档同构、目录不同，同样保留热词、繁转简）。
///
/// 另实现 [MultiPassTranscriber]：对同一段录音跑多条不同处理路径（原始/降噪
/// 音频 × VAD/整段分块），合并取长补短——离线识别是确定性的，同一路径重跑
/// 没有信息增益，多路的价值来自路径差异（工单 jiedev/today_echo#1 第二轮）。
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:echo_core/echo_core.dart'
    show
        EchoLog,
        ModelTier,
        MultiPassTranscriber,
        TranscriptPass,
        Transcriber,
        Utterance,
        charCountOf,
        echoLog,
        mergeTranscriptPasses,
        runLoggedIsolate;
import 'package:path/path.dart' as p;
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import '../media_validation.dart';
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
final class TieredTranscriber implements Transcriber, MultiPassTranscriber {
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

  /// VAD 最大语音段长（秒）；整段分块回退也复用它做块长。
  final double maxSpeechDuration;

  /// 超过该时长（秒）的录音只跑 A/B 两路：3 路耗时线性翻倍，长录音别拖太久。
  static const double longAudioSeconds = 300;

  @override
  Future<List<Utterance>> transcribe(String wavPath) async {
    // sherpa 的 readWave 对缺失/损坏文件会静默失败（采样率读成 0），错误面变成
    // 「只支持 16 kHz WAV，实际 0 Hz」；模型缺失时则是原生层空结果或崩溃。
    // 在这里先给出可行动的原因。async 包装让预检错误走 Future 通道。
    ensureReadableWav(wavPath);
    ensureModelArtifacts(this.paths.transcriptionModelFiles, label: '本机转写模型');
    final paths = this.paths;
    final glossary = List<String>.of(this.glossary);
    final numThreads = this.numThreads;
    final maxSpeech = maxSpeechDuration;
    final watch = Stopwatch()..start();
    EchoLog.debug(
      _logTag,
      '离线转写开始（档位 ${paths.tier.name}，文件 ${p.basename(wavPath)}，'
      '术语 ${glossary.length} 条，线程 $numThreads）',
    );
    try {
      final utterances = await runLoggedIsolate(
        () => _transcribeSync(wavPath, paths, glossary, numThreads, maxSpeech),
      );
      EchoLog.debug(
        _logTag,
        '离线转写结束：${utterances.length} 句 ${charCountOf(utterances)} 字'
        '（耗时 ${watch.elapsedMilliseconds}ms）',
      );
      return utterances;
    } catch (error, stackTrace) {
      EchoLog.error(
        _logTag,
        '离线转写失败（档位 ${paths.tier.name}，耗时 ${watch.elapsedMilliseconds}ms）',
        error,
        stackTrace,
      );
      rethrow;
    }
  }

  @override
  Future<List<Utterance>> transcribeMultiPass({
    required String rawPath,
    String? denoisedPath,
  }) async {
    if (rawPath.isEmpty) {
      throw StateError('原始音频已被清理，无法多路转写（只剩降噪版不足以支撑多路）');
    }
    ensureReadableWav(rawPath);
    ensureModelArtifacts(this.paths.transcriptionModelFiles, label: '本机转写模型');
    final denoised =
        (denoisedPath == null ||
            denoisedPath.isEmpty ||
            // 降噪失败时调用方回退成原始路径：同一文件不必再当「第三路」跑一遍。
            denoisedPath == rawPath ||
            !File(denoisedPath).existsSync())
        ? null
        : denoisedPath;
    final paths = this.paths;
    final glossary = List<String>.of(this.glossary);
    final numThreads = this.numThreads;
    final maxSpeech = maxSpeechDuration;
    final watch = Stopwatch()..start();
    EchoLog.debug(
      _logTag,
      '多路转写开始（档位 ${paths.tier.name}，文件 ${p.basename(rawPath)}，'
      '降噪版 ${denoised == null ? '无' : '有'}，术语 ${glossary.length} 条）',
    );
    try {
      final utterances = await runLoggedIsolate(
        () => _transcribeMultiPassSync(rawPath, denoised, paths, glossary, numThreads, maxSpeech),
      );
      EchoLog.debug(
        _logTag,
        '多路转写结束：${utterances.length} 句 ${charCountOf(utterances)} 字'
        '（耗时 ${watch.elapsedMilliseconds}ms）',
      );
      return utterances;
    } catch (error, stackTrace) {
      EchoLog.error(
        _logTag,
        '多路转写失败（档位 ${paths.tier.name}，耗时 ${watch.elapsedMilliseconds}ms）',
        error,
        stackTrace,
      );
      rethrow;
    }
  }
}

/// 本文件日志标签：与语音链路共用「语音」。
const _logTag = '语音';

/// 单路转写（VAD 切分 + 低覆盖回退），保留为 [TieredTranscriber.transcribe] 的实现。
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
    // 公开方法外层会统一记 error（含堆栈），这里不再重复。
    throw ArgumentError('只支持 16 kHz WAV，实际 ${wave.sampleRate} Hz：$wavPath');
  }
  echoLog(
    _logTag,
    '转写读取音频：${(wave.samples.length / SileroVoiceDetector.kSampleRate).toStringAsFixed(1)}s',
  );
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
  final utterances = buildUtterances(recognized);
  echoLog(
    _logTag,
    '单路转写完成：${spans.length} 段 → ${utterances.length} 句 '
    '${charCountOf(utterances)} 字（耗时 ${(watch.elapsedMilliseconds / 1000).toStringAsFixed(1)}s）',
  );
  return utterances;
}

/// 多路转写主入口（isolate 内同步执行）：
///
/// - **A 路**：原始音频 + Silero VAD 切分（现有主路径）；
/// - **B 路**：原始音频 + 整段固定分块（绕过 VAD，块长复用 maxSpeechDuration）；
/// - **C 路**：降噪版音频 + VAD 切分（噪声大时可能更准，作为第三票；降噪版
///   缺失或损坏时自动省略，不算失败）。
///
/// 时长超过 [TieredTranscriber.longAudioSeconds] 只跑 A/B（3 路耗时线性翻倍）。
/// 识别模型只加载一次，三路共用；各路句数/字数/耗时逐路打日志，文本不落日志
/// （隐私红线，只打长度与句数）。
List<Utterance> _transcribeMultiPassSync(
  String rawPath,
  String? denoisedPath,
  SpeechModelPaths paths,
  List<String> glossary,
  int numThreads,
  double maxSpeechDuration,
) {
  ensureSherpaBindings();
  final watch = Stopwatch()..start();
  final rawWave = sherpa.readWave(rawPath);
  if (rawWave.sampleRate != SileroVoiceDetector.kSampleRate) {
    // 公开方法外层会统一记 error（含堆栈），这里不再重复。
    throw ArgumentError('只支持 16 kHz WAV，实际 ${rawWave.sampleRate} Hz：$rawPath');
  }
  final rawSamples = normalizeLevel(rawWave.samples);
  final durationSeconds = rawSamples.length / SileroVoiceDetector.kSampleRate;
  final denoisedSamples = denoisedPath == null ? null : _readNormalized(denoisedPath);
  echoLog(
    _logTag,
    '多路转写开始：音频 ${durationSeconds.toStringAsFixed(1)}s，'
    '${denoisedSamples == null ? '无降噪路' : '含降噪路'}',
  );

  final recognizer = sherpa.OfflineRecognizer(
    sherpa.OfflineRecognizerConfig(model: recognizerModelConfig(paths, glossary, numThreads)),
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
  echoLog(
    '语音',
    '转写引擎就绪（档位 ${paths.tier.name}，'
        '模型加载 ${(watch.elapsedMilliseconds / 1000).toStringAsFixed(1)}s，'
        '音频 ${durationSeconds.toStringAsFixed(1)}s）',
  );

  final passes = <TranscriptPass>[];
  try {
    // A 路：原始音频 + VAD 切分。
    passes.add(
      _runPass(
        'raw+vad',
        rawSamples,
        _spansWithVadFallback(rawSamples, paths.vadModel, maxSpeechDuration),
        recognizer,
        paths,
        punctuation?.addPunct,
      ),
    );
    // B 路：原始音频 + 整段固定分块（绕过 VAD）。
    passes.add(
      _runPass(
        'raw+chunk',
        rawSamples,
        [
          for (final chunk in chunkWholeAudio(rawSamples, chunkSeconds: maxSpeechDuration))
            SpeechSpan(startSample: chunk.startSample, samples: chunk.samples),
        ],
        recognizer,
        paths,
        punctuation?.addPunct,
      ),
    );
    // C 路：降噪版音频 + VAD 切分。降噪版缺失时省略；时长超过阈值只跑 A/B。
    if (denoisedSamples != null && durationSeconds <= TieredTranscriber.longAudioSeconds) {
      passes.add(
        _runPass(
          'denoised+vad',
          denoisedSamples,
          _spansWithVadFallback(denoisedSamples, paths.vadModel, maxSpeechDuration),
          recognizer,
          paths,
          punctuation?.addPunct,
        ),
      );
    } else if (denoisedSamples != null) {
      echoLog(_logTag, '长录音（${durationSeconds.toStringAsFixed(0)}s）只跑 A/B 两路，省略降噪路');
    } else {
      EchoLog.warning(_logTag, '降噪版缺失或损坏，只跑原始音频两路');
    }
  } finally {
    recognizer.free();
    punctuation?.free();
  }

  final merged = mergeTranscriptPasses(passes);
  echoLog(
    '语音',
    '多路合并：${passes.length} 路（${passes.map((pass) => pass.name).join('、')}）'
        '→ 合并 ${merged.length} 句 ${charCountOf(merged)} 字',
  );
  echoLog('语音', '多路转写完成（总耗时 ${(watch.elapsedMilliseconds / 1000).toStringAsFixed(1)}s）');
  return merged;
}

/// 读一个 WAV 并做电平归一化；文件缺失返回 null（C 路省略）。
Float32List? _readNormalized(String wavPath) {
  try {
    final wave = sherpa.readWave(wavPath);
    if (wave.sampleRate != SileroVoiceDetector.kSampleRate) {
      EchoLog.warning(_logTag, '降噪文件采样率异常（${wave.sampleRate} Hz），跳过降噪路');
      return null;
    }
    return normalizeLevel(wave.samples);
  } catch (error) {
    EchoLog.warning(_logTag, '降噪文件读取失败，跳过降噪路：$error');
    return null;
  }
}

/// VAD 切分 + 低覆盖回退（与单路 [transcribe] 同一套质量评估与日志）。
List<SpeechSpan> _spansWithVadFallback(
  Float32List samples,
  String vadModelPath,
  double maxSpeechDuration,
) {
  var spans = splitSpeechSegments(
    samples,
    vadModelPath: vadModelPath,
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
    EchoLog.warning(
      _logTag,
      'VAD 切分质量不足（${quality.spanCount == 0 ? '0 段' : '覆盖率过低'}），'
      '回退整段分块识别（每块 ${maxSpeechDuration.toStringAsFixed(0)}s）',
    );
    spans = [
      for (final chunk in chunkWholeAudio(samples, chunkSeconds: maxSpeechDuration))
        SpeechSpan(startSample: chunk.startSample, samples: chunk.samples),
    ];
  }
  return spans;
}

/// 跑一路识别：切分好的段逐个送识别器，返回带路名的结果并打一行日志。
TranscriptPass _runPass(
  String name,
  Float32List samples,
  List<SpeechSpan> spans,
  sherpa.OfflineRecognizer recognizer,
  SpeechModelPaths paths,
  String Function(String)? addPunct,
) {
  final watch = Stopwatch()..start();
  final recognized = <RecognizedSpan>[];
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
        text: postProcessText(raw, paths.tier, addPunct),
      ),
    );
  }
  final utterances = buildUtterances(recognized);
  final chars = charCountOf(utterances);
  echoLog(
    '语音',
    '$name 路：${spans.length} 段 → ${utterances.length} 句 $chars 字'
        '（耗时 ${(watch.elapsedMilliseconds / 1000).toStringAsFixed(1)}s）',
  );
  return TranscriptPass(name: name, utterances: utterances);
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
    EchoLog.warning(_logTag, '识别结果解析失败，已从原始输出抢救文本（${recovered.length} 字）');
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
