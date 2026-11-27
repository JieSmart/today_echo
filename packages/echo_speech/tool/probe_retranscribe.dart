/// 工单探针（第二轮）：多路转写 A/B/C 对照与合并结果。
///
/// 三路定义：
/// - A：原始音频 + Silero VAD 切分（主路径）；
/// - B：原始音频 + 整段固定分块（绕过 VAD）；
/// - C：降噪版音频 + VAD 切分（降噪版缺失时省略）。
///
/// 各路的句数/字数/耗时由 [TieredTranscriber.transcribeMultiPass] 内部逐路打
/// 日志（`<路名> 路：N 段 → N 句 N 字`），本脚本汇总打印合并结果，并对照
/// 单路 transcribe（旧路径）验证「合并 ≥ 最优单路」。
///
/// 运行（在 packages/echo_speech 目录下）：
/// `dart run tool/probe_retranscribe.dart <wav 路径> ...`
/// 不带参数时用内置默认样本集。模型根目录默认 `.models`，可用
/// `--models-root=<路径>` 覆盖。
library;

import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:echo_speech/src/asr/tiered_transcriber.dart';
import 'package:echo_speech/src/model_manifest.dart';
import 'package:echo_speech/src/native_init.dart';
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
  final transcriber = TieredTranscriber(paths: paths);

  // 旧单路（A 路同型：VAD 切分）做对照基线。
  final singleWatch = Stopwatch()..start();
  final single = await transcriber.transcribe(wavPath);
  singleWatch.stop();
  final singleChars = charCountOf(single);
  // ignore: avoid_print
  print(
    '旧单路 transcribe：${single.length} 句 $singleChars 字'
    '（耗时 ${(singleWatch.elapsedMilliseconds / 1000).toStringAsFixed(1)}s）'
    '「${_clip(single.map((u) => u.text).join(' / '))}」',
  );

  // 多路：各路结果由内部 echoLog 打印（raw+vad / raw+chunk / denoised+vad）。
  final multiWatch = Stopwatch()..start();
  final merged = await transcriber.transcribeMultiPass(rawPath: wavPath);
  multiWatch.stop();
  final mergedChars = charCountOf(merged);
  // ignore: avoid_print
  print(
    '多路合并：${merged.length} 句 $mergedChars 字'
    '（耗时 ${(multiWatch.elapsedMilliseconds / 1000).toStringAsFixed(1)}s）'
    '「${_clip(merged.map((u) => u.text).join(' / '))}」',
  );
  // ignore: avoid_print
  print('合并 ≥ 单路：$mergedChars ≥ $singleChars → ${mergedChars >= singleChars}');
}

String _clip(String text) => text.isEmpty
    ? '<空>'
    : text.length > 120
    ? '${text.substring(0, 120)}…'
    : text;
