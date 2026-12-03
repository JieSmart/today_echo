/// 说话人分离实现：pyannote / reverb v2 分段 + 声纹（低/中档 CAM++，高档与
/// max 档 ERes2NetV2）+ 快速聚类，再做声纹质心复校验（1~2 轮改判，见
/// [speaker_reverify]）与相邻同说话人段合并。
///
/// 计算全部放在后台 isolate 的同步函数里完成，原生对象 finally 释放；
/// 已知人数用 numClusters，否则用聚类阈值。
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:echo_core/echo_core.dart'
    show Diarizer, EchoLog, SpeakerTurn, echoLog, runLoggedIsolate;
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import '../asr/level_normalizer.dart';
import '../denoise/sherpa_denoiser.dart' show denoiseSamplesSync;
import '../media_validation.dart';
import '../model_manifest.dart';
import '../native_init.dart';
import '../vad/silero_voice_detector.dart';
import '../vad/speech_segmenter.dart';
import 'speaker_reverify.dart';
import 'vad_fallback.dart';

/// 基于 sherpa-onnx OfflineSpeakerDiarization 的实现。
final class SherpaDiarizer implements Diarizer {
  SherpaDiarizer({
    required this.paths,
    this.clusterThreshold = 0.5,
    this.minDurationOn = 0.2,
    this.minDurationOff = 0.5,
    this.numThreads = 2,
    this.reverifyMinSegmentSeconds = 0.6,
    this.reverifyMargin = 0.10,
    this.reverifyThreshold = 0.30,
    this.reverifyMaxRounds = 2,
    this.enableVadFallback = true,
    this.fallbackVadThreshold = 0.55,
    this.fallbackVadMinSilence = 0.1,
    this.fallbackVadMinSpeech = 0.1,
    this.fallbackClusterThreshold = 0.5,
  });

  /// 模型路径。
  final SpeechModelPaths paths;

  /// 未知人数时的聚类相似度阈值（越小越容易合并、人数越少）。
  final double clusterThreshold;

  /// 短于该秒数的发言段被丢弃 / 相邻同说话人段合并间隔。
  final double minDurationOn;
  final double minDurationOff;

  final int numThreads;

  /// 复校验最短段时长（秒）：短于它的段声纹嵌入不可靠，不参与改判、
  /// 也不参与质心，保持分离器原判。
  final double reverifyMinSegmentSeconds;

  /// 复校验改判条件之一：与全部其他质心里最高者的相似度，要比与自己质心的
  /// 高出至少该值（明显更像别人）。
  final double reverifyMargin;

  /// 复校验改判条件之二：与自己质心的相似度低于该值（确实不像自己才改，
  /// 避免「两边都像」时被高 margin 抖动误改）。
  final double reverifyThreshold;

  /// 复校验总轮数上限；某轮零改判提前结束。
  final int reverifyMaxRounds;

  /// pyannote 只切出不足 2 段（密集对话漏切、整段漏检）时，改用灵敏 VAD
  /// 重切 + 声纹贪心聚类的回退路径（见 [vad_fallback]）。
  final bool enableVadFallback;

  /// 回退 VAD 的出声阈值。真实密集对话里换人停顿填着背景噪声（RMS
  /// 150-200），阈值低了会把「123/456」熔成一段；0.55 配合降噪先行
  /// （停顿噪声被 GTCRN 压掉后静音可判）实测能切对换人停顿。
  final double fallbackVadThreshold;

  /// 回退 VAD 的最短静音（秒）：换人停顿 <0.3s 也能切开，0.1 实测覆盖
  /// 0.35s 级别的密集对话停顿。
  final double fallbackVadMinSilence;

  /// 回退 VAD 的最短语音（秒）。
  final double fallbackVadMinSpeech;

  /// 回退声纹贪心聚类的相似度阈值。
  final double fallbackClusterThreshold;

  @override
  Future<List<SpeakerTurn>> diarize(String wavPath, {int? numSpeakers}) async {
    // 模型缺失/文件损坏时先给可行动的原因；原生层对缺文件常常只返回空段，
    // 上层会误以为「这段只有一个人」，而不是去修模型。
    ensureReadableWav(wavPath);
    ensureModelArtifacts(paths.diarizationModelFiles, label: '说话人分离模型');
    final watch = Stopwatch()..start();
    EchoLog.debug(
      '语音',
      '说话人分离开始（文件 ${wavPath.split('/').last}，已知人数 ${numSpeakers ?? '未知'}，'
          '回退 ${enableVadFallback ? '开' : '关'}）',
    );
    try {
      final turns = await runLoggedIsolate(
        () => _diarizeSync(
          wavPath,
          numSpeakers,
          reverifyMinSegmentSeconds,
          reverifyMargin,
          reverifyThreshold,
          reverifyMaxRounds,
          enableVadFallback,
          fallbackVadThreshold,
          fallbackVadMinSilence,
          fallbackVadMinSpeech,
          fallbackClusterThreshold,
        ),
      );
      EchoLog.debug(
        '语音',
        '说话人分离结束：${turns.length} 段，'
            '${turns.map((t) => t.speaker).toSet().length} 个说话人'
            '（耗时 ${watch.elapsedMilliseconds}ms）',
      );
      return turns;
    } catch (error, stackTrace) {
      EchoLog.error('语音', '说话人分离失败（耗时 ${watch.elapsedMilliseconds}ms）', error, stackTrace);
      rethrow;
    }
  }

  List<SpeakerTurn> _diarizeSync(
    String wavPath,
    int? numSpeakers,
    double reverifyMinSegmentSeconds,
    double reverifyMargin,
    double reverifyThreshold,
    int reverifyMaxRounds,
    bool enableVadFallback,
    double fallbackVadThreshold,
    double fallbackVadMinSilence,
    double fallbackVadMinSpeech,
    double fallbackClusterThreshold,
  ) {
    ensureSherpaBindings();
    final watch = Stopwatch()..start();
    final wave = sherpa.readWave(wavPath);
    echoLog(
      '语音',
      '说话人分离开始：音频 ${(wave.samples.length / SileroVoiceDetector.kSampleRate).toStringAsFixed(1)}s，'
          '${wave.sampleRate} Hz，已知人数 ${numSpeakers ?? '未知'}',
    );
    final diarizer = sherpa.OfflineSpeakerDiarization(
      sherpa.OfflineSpeakerDiarizationConfig(
        segmentation: sherpa.OfflineSpeakerSegmentationModelConfig(
          pyannote: sherpa.OfflineSpeakerSegmentationPyannoteModelConfig(
            model: paths.segmentationModel,
          ),
          numThreads: numThreads,
          debug: false,
        ),
        embedding: sherpa.SpeakerEmbeddingExtractorConfig(
          model: paths.speakerEmbeddingModel,
          numThreads: numThreads,
          debug: false,
        ),
        clustering: sherpa.FastClusteringConfig(
          numClusters: numSpeakers ?? -1,
          threshold: clusterThreshold,
        ),
        minDurationOn: minDurationOn,
        minDurationOff: minDurationOff,
      ),
    );
    try {
      if (wave.sampleRate != diarizer.sampleRate) {
        // 公开方法外层会统一记 error（含堆栈），这里不再重复。
        throw ArgumentError(
          '分离模型要求 ${diarizer.sampleRate} Hz，文件是 ${wave.sampleRate} Hz：'
          '$wavPath',
        );
      }
      // 声纹提取同样受电平影响；降噪后电平被压低，先拉回工作区间再分离。
      final Float32List samples = normalizeLevel(wave.samples);
      final segments = diarizer.process(samples: samples);
      // pyannote 在密集对话（换人停顿 <0.3s）只切 1 段、整段漏检时切 0 段，
      // 聚类无向量可分：走灵敏 VAD 重切 + 声纹贪心聚类的回退（已知单人除外）。
      if (segments.length < 2 && numSpeakers != 1 && enableVadFallback) {
        EchoLog.warning('语音', 'pyannote 只切出 ${segments.length} 段（不足 2 段），改走灵敏 VAD + 声纹聚类回退');
        // 降噪先行：换人停顿里的背景噪声（实测 RMS 150-200）会被 silero 判成
        // 语音，把相邻两句熔成一段；GTCRN 降噪后停顿 RMS 降到个位数，默认
        // 参数即可切对。降噪样本直接喂 VAD，不过 normalizeLevel——它只放大
        // 不衰减，会把停顿里被压掉的残余噪声再放大回去，抵消降噪效果（实测
        // 「降噪+normalizeLevel+VAD」从 4 段退回 3 段）。降噪失败（模型缺失）
        // 时降级用归一化原始采样，靠收紧后的 VAD 参数兜底。
        Float32List vadInput;
        try {
          vadInput = denoiseSamplesSync(
            wave.samples,
            denoiserModel: paths.denoiserModel,
            denoiserKind: paths.denoiserKind,
            numThreads: numThreads,
          );
        } catch (e) {
          EchoLog.warning('语音', '回退前降噪失败（$e），用归一化原始采样走 VAD 兜底参数');
          vadInput = samples;
        }
        return _vadFallback(vadInput, samples, segments, numSpeakers);
      }
      final reassigned = _reverify(
        samples,
        segments,
        reverifyMinSegmentSeconds,
        reverifyMargin,
        reverifyThreshold,
        reverifyMaxRounds,
      );
      final turns = <SpeakerTurn>[];
      for (var i = 0; i < segments.length; i++) {
        turns.add(
          SpeakerTurn(
            start: _secondsToDuration(segments[i].start),
            end: _secondsToDuration(segments[i].end),
            // sherpa-onnx 的说话人编号从 0 开始，领域模型约定从 1 开始。
            speaker: reassigned[i] + 1,
          ),
        );
      }
      // 复校验改判可能让相邻段变成同一人；按领域模型口径合并首尾相接的片。
      final merged = mergeAdjacentTurns(turns);
      echoLog(
        '语音',
        '说话人分离完成：${merged.map((t) => t.speaker).toSet().length} 个说话人'
            '（${merged.length} 段发言，原始 ${segments.length} 段，'
            '耗时 ${(watch.elapsedMilliseconds / 1000).toStringAsFixed(1)}s）',
      );
      return merged;
    } finally {
      diarizer.free();
    }
  }

  /// VAD 回退：pyannote 只切出不足 2 段时，用灵敏 VAD 重切采样、逐段提声纹
  /// 嵌入，跑 [assignSpeakersByVadSegments] 贪心聚类指派说话人（编号 +1 对齐
  /// 领域模型「从 1 起」）并合并相邻同说话人段。VAD 也只切出不足 2 段时按
  /// 单说话人兜底（speaker 1 覆盖 pyannote 段或全音频）。
  ///
  /// [vadSamples] 是喂给 VAD 的采样（降噪先行路径传降噪样本，未降噪则与
  /// [normalizedSamples] 相同）；声纹嵌入统一从归一化采样 [normalizedSamples]
  /// 按段界切片提取，与主链路复校验同口径，保证段界变化不改变嵌入电平。
  List<SpeakerTurn> _vadFallback(
    Float32List vadSamples,
    Float32List normalizedSamples,
    List<sherpa.OfflineSpeakerDiarizationSegment> pyannoteSegments,
    int? numSpeakers,
  ) {
    final spans = splitSpeechSegments(
      vadSamples,
      vadModelPath: paths.vadModel,
      threshold: fallbackVadThreshold,
      minSilenceDuration: fallbackVadMinSilence,
      minSpeechDuration: fallbackVadMinSpeech,
    );
    final extractor = sherpa.SpeakerEmbeddingExtractor(
      config: sherpa.SpeakerEmbeddingExtractorConfig(
        model: paths.speakerEmbeddingModel,
        numThreads: numThreads,
        debug: false,
      ),
    );
    List<SpeakerTurn> turns;
    try {
      final fallbackSegments = <FallbackSegment>[
        for (final span in spans)
          FallbackSegment(
            startSeconds: span.startSample / SileroVoiceDetector.kSampleRate,
            durationSeconds: span.samples.length / SileroVoiceDetector.kSampleRate,
            embedding:
                _extractEmbedding(
                  extractor,
                  _sliceSamples(
                    normalizedSamples,
                    span.startSample / SileroVoiceDetector.kSampleRate,
                    span.endSample / SileroVoiceDetector.kSampleRate,
                  ),
                ) ??
                const [],
          ),
      ];
      final assignment = assignSpeakersByVadSegments(
        fallbackSegments,
        clusterThreshold: fallbackClusterThreshold,
        numSpeakers: numSpeakers,
      );
      turns = [
        for (var i = 0; i < fallbackSegments.length; i++)
          SpeakerTurn(
            start: _secondsToDuration(fallbackSegments[i].startSeconds),
            end: _secondsToDuration(
              fallbackSegments[i].startSeconds + fallbackSegments[i].durationSeconds,
            ),
            // 回退编号从 0 开始，领域模型约定从 1 开始。
            speaker: assignment.speakers[i] + 1,
          ),
      ];
    } finally {
      extractor.free();
    }
    if (turns.length < 2) {
      // VAD 也只切出不足 2 段（或 0 段）：单说话人兜底，覆盖 pyannote 段
      // 或全音频，不留空结果。
      echoLog('语音', '回退仍单段：VAD 只切出 ${spans.length} 段，按单说话人输出');
      if (pyannoteSegments.isNotEmpty) {
        turns = [
          for (final segment in pyannoteSegments)
            SpeakerTurn(
              start: _secondsToDuration(segment.start),
              end: _secondsToDuration(segment.end),
              speaker: 1,
            ),
        ];
      } else {
        turns = [
          SpeakerTurn(
            start: Duration.zero,
            end: _secondsToDuration(normalizedSamples.length / SileroVoiceDetector.kSampleRate),
            speaker: 1,
          ),
        ];
      }
      return mergeAdjacentTurns(turns);
    }
    final merged = mergeAdjacentTurns(turns);
    echoLog(
      '语音',
      'pyannote 仅 ${pyannoteSegments.length} 段，走 VAD 回退：'
          'VAD ${spans.length} 段 → ${merged.map((t) => t.speaker).toSet().length} 个说话人',
    );
    return merged;
  }

  /// 声纹质心复校验：对时长达标（≥ [reverifyMinSegmentSeconds]）的段从归一化
  /// 后的采样里切片提取嵌入，跑 [reverifySpeakers] 改判（短段在纯函数内跳过、
  /// 保持原编号）；返回与 [segments] 同序的说话人编号（0 起）。
  List<int> _reverify(
    Float32List samples,
    List<sherpa.OfflineSpeakerDiarizationSegment> segments,
    double reverifyMinSegmentSeconds,
    double reverifyMargin,
    double reverifyThreshold,
    int reverifyMaxRounds,
  ) {
    if (segments.isEmpty) return const [];
    final extractor = sherpa.SpeakerEmbeddingExtractor(
      config: sherpa.SpeakerEmbeddingExtractorConfig(
        model: paths.speakerEmbeddingModel,
        numThreads: numThreads,
        debug: false,
      ),
    );
    final verified = <ReverifySegment>[];
    try {
      for (final segment in segments) {
        final duration = segment.end - segment.start;
        if (duration < reverifyMinSegmentSeconds) {
          // 短段嵌入不可靠：直接以原编号参与输出，不送复校验。
          verified.add(
            ReverifySegment(speaker: segment.speaker, embedding: const [], durationSeconds: 0),
          );
          continue;
        }
        final embedding = _extractEmbedding(
          extractor,
          _sliceSamples(samples, segment.start, segment.end),
        );
        verified.add(
          ReverifySegment(
            speaker: segment.speaker,
            embedding: embedding ?? const [],
            durationSeconds: duration,
          ),
        );
      }
    } finally {
      extractor.free();
    }
    if (!verified.any((s) => s.embedding.isNotEmpty)) {
      // 一段嵌入都没提取成功（模型缺失等）：全部保持原判。
      EchoLog.warning('语音', '声纹复校验未提取到任何嵌入，全部保持原判（${segments.length} 段）');
      return [for (final s in segments) s.speaker];
    }
    final extracted = verified.where((s) => s.embedding.isNotEmpty).length;
    final result = reverifySpeakers(
      verified,
      margin: reverifyMargin,
      threshold: reverifyThreshold,
      maxRounds: reverifyMaxRounds,
      minSegmentSeconds: reverifyMinSegmentSeconds,
    );
    EchoLog.debug(
      '语音',
      '声纹复校验：$extracted/${segments.length} 段有嵌入，'
          '${result.changedPerRound.length} 轮改判 '
          '${result.changedPerRound.fold<int>(0, (sum, n) => sum + n)} 段',
    );
    return result.speakers;
  }

  /// 对一段采样提取 L2 归一化声纹嵌入；空段、未就绪或零嵌入返回 null。
  List<double>? _extractEmbedding(sherpa.SpeakerEmbeddingExtractor extractor, Float32List span) {
    if (span.isEmpty) return null;
    final stream = extractor.createStream();
    try {
      stream.acceptWaveform(samples: span, sampleRate: SileroVoiceDetector.kSampleRate);
      if (!extractor.isReady(stream)) return null;
      final embedding = extractor.compute(stream);
      var norm = 0.0;
      for (final v in embedding) {
        norm += v * v;
      }
      norm = math.sqrt(norm);
      if (norm == 0) return null;
      return [for (final v in embedding) v / norm];
    } finally {
      stream.free();
    }
  }

  static Float32List _sliceSamples(Float32List samples, double startSec, double endSec) {
    final start = (startSec * SileroVoiceDetector.kSampleRate).round().clamp(0, samples.length);
    final end = (endSec * SileroVoiceDetector.kSampleRate).round().clamp(start, samples.length);
    return Float32List.sublistView(samples, start, end);
  }

  static Duration _secondsToDuration(double seconds) =>
      Duration(microseconds: (seconds * 1e6).round());
}
