/// sherpa-onnx OfflineSpeechDenoiser 降噪实现：读入 WAV，分块送降噪器，输出
/// 16 kHz WAV。模型按档位选型：max 档用 DPDFNet8，其余档位用 GTCRN。
///
/// DPDFNet8 对电平的影响与 GTCRN 可能不同（GTCRN 实测整体压低 8–13 dB，
/// DPDFNet8 尚未实测）——降噪版仍是转写、说话人分离与回放的输入，下游
/// normalizeLevel 电平拉回逻辑保留：若 DPDFNet8 压得更少，归一化增益自然
/// 落在 1.0 附近、无需改链路；待实测后在注释校准结论。
///
/// 分块原因：sherpa_onnx 的 `run()` 按整段处理，60 分钟 16 kHz float 约
/// 230 MB；按默认 30 秒一块处理，单块原生缓冲峰值仅约 1.9 MB，避免整段
/// 输入/输出同时在内存里翻倍。边界影响：GTCRN 的感受野很小（约几十毫秒），
/// 每块独立降噪在块边界可能产生数毫秒级别的细微不连续，对后续转写无实质
/// 影响。
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:echo_core/echo_core.dart' show Denoiser, EchoLog, echoLog, runLoggedIsolate;
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import '../model_manifest.dart';
import '../native_init.dart';
import 'chunking.dart';

/// 把 16 kHz 采样整段降噪，返回降噪后的采样（内存级，无临时文件）。
///
/// 这是降噪计算的本体，[SherpaDenoiser]（文件级契约）与说话人分离 VAD
/// 回退（sherpa_diarizer 的降噪先行）共用；输入采样率必须为 16 kHz。
/// 分块原因与边界影响见文件头注释。
Float32List denoiseSamplesSync(
  Float32List samples, {
  required String denoiserModel,
  required DenoiserModelKind denoiserKind,
  int numThreads = 1,
  double chunkSeconds = 30.0,
}) {
  ensureSherpaBindings();
  const targetRate = 16000;
  final denoiser = sherpa.OfflineSpeechDenoiser(
    sherpa.OfflineSpeechDenoiserConfig(
      model: switch (denoiserKind) {
        DenoiserModelKind.gtcrn => sherpa.OfflineSpeechDenoiserModelConfig(
          gtcrn: sherpa.OfflineSpeechDenoiserGtcrnModelConfig(model: denoiserModel),
          numThreads: numThreads,
          debug: false,
        ),
        DenoiserModelKind.dpdfnet => sherpa.OfflineSpeechDenoiserModelConfig(
          dpdfnet: sherpa.OfflineSpeechDenoiserDpdfNetModelConfig(model: denoiserModel),
          numThreads: numThreads,
          debug: false,
        ),
      },
    ),
  );
  try {
    final watch = Stopwatch()..start();
    echoLog(
      '语音',
      '降噪开始（${denoiserKind.name}，输入 ${(samples.length / targetRate).toStringAsFixed(1)}s）',
    );
    final chunks = splitChunks(samples.length, (chunkSeconds * 16000).round());
    final outputs = <Float32List>[];
    var outputLength = 0;
    for (var i = 0; i < chunks.length; i++) {
      final chunk = chunks[i];
      try {
        final denoised = denoiser.run(
          samples: samples.sublist(chunk.startSample, chunk.endSample),
          sampleRate: targetRate,
        );
        outputs.add(denoised.samples);
        outputLength += denoised.samples.length;
      } catch (error, stackTrace) {
        EchoLog.error(
          '语音',
          '降噪失败（${denoiserKind.name}，第 ${i + 1}/${chunks.length} 块）',
          error,
          stackTrace,
        );
        rethrow;
      }
    }
    final combined = Float32List(outputLength);
    var offset = 0;
    for (final part in outputs) {
      combined.setAll(offset, part);
      offset += part.length;
    }
    echoLog(
      '语音',
      '降噪完成（${chunks.length} 块 → ${(outputLength / targetRate).toStringAsFixed(1)}s，'
          '耗时 ${(watch.elapsedMilliseconds / 1000).toStringAsFixed(1)}s）',
    );
    return combined;
  } finally {
    denoiser.free();
  }
}

/// 基于 sherpa-onnx OfflineSpeechDenoiser 的降噪器：按 [SpeechModelPaths]
/// 的档位选模型（max → DPDFNet8，其余 → GTCRN），契约 [Denoiser] 不变。
final class SherpaDenoiser implements Denoiser {
  SherpaDenoiser({required this.paths, this.chunkSeconds = 30.0, this.numThreads = 1});

  /// 模型路径（含档位信息，降噪模型形态见 [SpeechModelPaths.denoiserKind]）。
  final SpeechModelPaths paths;

  /// 每块时长（秒）。降噪模型只支持 16 kHz 输入。
  final double chunkSeconds;

  final int numThreads;

  @override
  Future<void> denoise({required String inputPath, required String outputPath}) async {
    EchoLog.debug(
      '语音',
      '降噪任务开始（输入 ${inputPath.split('/').last} → 输出 ${outputPath.split('/').last}）',
    );
    await runLoggedIsolate(() => _denoiseSync(inputPath, outputPath));
    EchoLog.debug('语音', '降噪任务完成（输出 ${outputPath.split('/').last}）');
  }

  void _denoiseSync(String inputPath, String outputPath) {
    ensureSherpaBindings();
    final wave = sherpa.readWave(inputPath);
    const targetRate = 16000;
    if (wave.sampleRate != targetRate) {
      EchoLog.error('语音', '降噪输入采样率不符：${wave.sampleRate} Hz（需要 16 kHz）');
      throw ArgumentError('降噪模型只支持 $targetRate Hz 输入，实际 ${wave.sampleRate} Hz：$inputPath');
    }
    final combined = denoiseSamplesSync(
      wave.samples,
      denoiserModel: paths.denoiserModel,
      denoiserKind: paths.denoiserKind,
      numThreads: numThreads,
      chunkSeconds: chunkSeconds,
    );
    File(outputPath).parent.createSync(recursive: true);
    final ok = sherpa.writeWave(filename: outputPath, samples: combined, sampleRate: targetRate);
    if (!ok) {
      EchoLog.error('语音', '写降噪 WAV 失败（${(combined.length / targetRate).toStringAsFixed(1)}s）');
      throw StateError('写降噪 WAV 失败：$outputPath');
    }
  }
}
