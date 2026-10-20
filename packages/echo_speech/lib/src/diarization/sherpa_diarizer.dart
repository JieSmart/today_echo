/// 说话人分离实现：pyannote 分段 + 声纹（低/中档 CAM++，高档 ERes2NetV2）+ 快速聚类。
/// 计算放在后台 isolate；已知人数用 numClusters，否则用聚类阈值。
library;

import 'dart:isolate';
import 'dart:typed_data';

import 'package:echo_core/echo_core.dart' show Diarizer, SpeakerTurn, echoLog;
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import '../asr/level_normalizer.dart';
import '../model_manifest.dart';
import '../native_init.dart';

/// 基于 sherpa-onnx OfflineSpeakerDiarization 的实现。
final class SherpaDiarizer implements Diarizer {
  SherpaDiarizer({
    required this.paths,
    this.clusterThreshold = 0.5,
    this.minDurationOn = 0.2,
    this.minDurationOff = 0.5,
    this.numThreads = 2,
  });

  /// 模型路径。
  final SpeechModelPaths paths;

  /// 未知人数时的聚类相似度阈值（越小越容易合并、人数越少）。
  final double clusterThreshold;

  /// 短于该秒数的发言段被丢弃 / 相邻同说话人段合并间隔。
  final double minDurationOn;
  final double minDurationOff;

  final int numThreads;

  @override
  Future<List<SpeakerTurn>> diarize(String wavPath, {int? numSpeakers}) {
    return Isolate.run(() => _diarizeSync(wavPath, numSpeakers));
  }

  List<SpeakerTurn> _diarizeSync(String wavPath, int? numSpeakers) {
    ensureSherpaBindings();
    final wave = sherpa.readWave(wavPath);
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
        throw ArgumentError(
          '分离模型要求 ${diarizer.sampleRate} Hz，文件是 ${wave.sampleRate} Hz：'
          '$wavPath',
        );
      }
      // 声纹提取同样受电平影响；降噪后电平被压低，先拉回工作区间再分离。
      final Float32List samples = normalizeLevel(wave.samples);
      final segments = diarizer.process(samples: samples);
      final turns = <SpeakerTurn>[];
      for (final segment in segments) {
        turns.add(
          SpeakerTurn(
            start: _secondsToDuration(segment.start),
            end: _secondsToDuration(segment.end),
            // sherpa-onnx 的说话人编号从 0 开始，领域模型约定从 1 开始。
            speaker: segment.speaker + 1,
          ),
        );
      }
      echoLog(
        '语音',
        '说话人分离完成：${turns.map((t) => t.speaker).toSet().length} 个说话人'
            '（${turns.length} 段发言）',
      );
      return turns;
    } finally {
      diarizer.free();
    }
  }

  static Duration _secondsToDuration(double seconds) =>
      Duration(microseconds: (seconds * 1e6).round());
}
