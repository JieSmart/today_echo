/// 工单探针：复现「录制结束后的重新识别结果不准 / 甚至识别不到文字稿」。
///
/// 用真实样本（fixtures 与 Downloads 的真实录音）走 TieredTranscriber 链路，
/// 输出 VAD 段数、语音覆盖率、增益与句数，验证：
/// 1. 正常电平输入的基线（段数 / 覆盖率 / 句数）；
/// 2. 低电平输入（模拟 GTCRN 降噪后 −8 ~ −13 dB）的退化程度；
/// 3. 修复后回退链路能否恢复。
///
/// 运行（在 packages/echo_speech 目录下）：
/// `dart run tool/probe_retranscribe.dart <wav 路径> ...`
/// 不带参数时用内置默认样本集。模型根目录默认 `.models`，可用
/// `--models-root=<路径>` 覆盖。
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:echo_core/echo_core.dart';
import 'package:echo_speech/src/asr/tiered_transcriber.dart';
import 'package:echo_speech/src/model_manifest.dart';
import 'package:echo_speech/src/native_init.dart';
import 'package:echo_speech/src/vad/speech_segmenter.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

Future<void> main(List<String> args) async {
  var modelsRoot = '.models';
  final wavs = <String>[];
  for (final arg in args) {
    if (arg.startsWith('--models-root=')) {
      modelsRoot = arg.substring('--models-root='.length);
    } else {
      wavs.add(arg);
    }
  }
  final targets = wavs.isNotEmpty
      ? wavs
      : [
          '.models/fixtures/zh.wav',
          '.models/fixtures/meeting_terms_quiet.wav',
          '.models/fixtures/denoised.wav',
        ];

  ensureSherpaBindings();
  for (final wav in targets) {
    if (!File(wav).existsSync()) {
      // ignore: avoid_print
      print('跳过（不存在）：$wav');
      continue;
    }
    await probe(wav, modelsRoot);
  }
}

Future<void> probe(String wavPath, String modelsRoot) async {
  // ignore: avoid_print
  print('==== $wavPath');
  final wave = sherpa.readWave(wavPath);
  final seconds = wave.samples.length / 16000;
  // ignore: avoid_print
  print('时长 ${seconds.toStringAsFixed(1)}s，采样 ${wave.samples.length}');

  final paths = SpeechModelPaths(modelsRoot, ModelTier.medium);

  // 基线：原电平走 VAD。
  final base = splitSpeechSegments(wave.samples, vadModelPath: paths.vadModel);
  final baseCoverage = coverage(wave.samples.length, base);
  // ignore: avoid_print
  print(
    '原电平：${base.length} 段，覆盖率 ${(baseCoverage * 100).toStringAsFixed(1)}%，'
    '段长 ${base.map((s) => (s.samples.length / 16000).toStringAsFixed(1)).join('/')}s',
  );

  // 压低 10 dB（×0.316）模拟 GTCRN 降噪后的电平，再走完整转写链路
  // （链路内部会 normalizeLevel，理论上应恢复）。
  final quiet = Float32List(wave.samples.length);
  for (var i = 0; i < quiet.length; i++) {
    quiet[i] = wave.samples[i] * 0.316;
  }
  final quietWav = '${Directory.systemTemp.path}/probe_quiet.wav';
  sherpa.writeWave(filename: quietWav, samples: quiet, sampleRate: 16000);

  final transcriber = TieredTranscriber(paths: paths);
  final sw = Stopwatch()..start();
  final utterances = await transcriber.transcribe(quietWav);
  sw.stop();
  final text = utterances.map((u) => u.text).join();
  // ignore: avoid_print
  print(
    '低电平（×0.316）转写：${utterances.length} 句，'
    '耗时 ${sw.elapsedMilliseconds}ms，文本「${text.isEmpty
        ? '<空>'
        : text.length > 60
        ? '${text.substring(0, 60)}…'
        : text}」',
  );
  File(quietWav).deleteSync();
}

double coverage(int totalSamples, List<SpeechSpan> spans) {
  if (totalSamples == 0) return 0;
  var speech = 0;
  for (final s in spans) {
    speech += s.samples.length;
  }
  return speech / totalSamples;
}
