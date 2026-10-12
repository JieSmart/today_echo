/// 验收测试的语音素材生成：macOS `say` 合成中文语音、静音/底噪拼接、WAV 写盘。
///
/// - [SpeechMaterial.synthesize]：`say -v <voice>` 生成 aiff，`afconvert` 转成
///   16 kHz 单声道 PCM16 WAV，读回 float 采样（用 echo_audio 的 [readMonoFloat]）；
/// - [SpeechMaterial.silence]：指定时长的静音，可叠加微弱白噪声（默认 RMS≈0.003）
///   模拟真实底噪；
/// - [SpeechMaterial.concat]：把多段采样顺序拼接；
/// - [SpeechMaterial.writeWav]：用 `wav` 包写出经典 fmt=16 的 16 kHz 单声道
///   PCM16 WAV。注意：不用 echo_audio 的 [WavSegmentWriter] 写测试素材——它写
///   WAVE_FORMAT_EXTENSIBLE（fmt 块 40 字节），sherpa-onnx 的 readWave 解析不了
///   （见验收汇报的集成问题）；测试素材要同时被 WavFileFrameSource（wav_io）与
///   echo_speech（sherpa readWave）读入，必须用经典头。
///
/// 素材只在测试运行时生成到临时目录，不进仓库。
library;

import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:echo_audio/echo_audio.dart';
import 'package:wav/wav.dart';

final class SpeechMaterial {
  SpeechMaterial._();

  /// 用 macOS `say` 合成语音并转成 16 kHz 单声道采样。
  ///
  /// [voice] 为 say 的音色名（如 `Tingting`、`Reed`）；[workDir] 存放中间文件。
  static Float32List synthesize({
    required String voice,
    required String text,
    required Directory workDir,
  }) {
    workDir.createSync(recursive: true);
    final aiff = '${workDir.path}/tmp_$voice.aiff';
    final wav = '${workDir.path}/tmp_$voice.wav';
    _run('say', ['-v', voice, '-o', aiff, text]);
    _run('afconvert', ['-f', 'WAVE', '-d', 'LEI16@16000', '-c', '1', aiff, wav]);
    final samples = readMonoFloat(wav);
    File(aiff).deleteSync();
    File(wav).deleteSync();
    return samples;
  }

  /// 静音段：[duration] 时长，叠加幅度按 [noiseRms] 控制的均匀白噪声模拟底噪。
  ///
  /// [noiseRms] 为 0 时是纯数字零；均匀分布噪声的 RMS = 幅度/√3，据此换算幅度。
  static Float32List silence(Duration duration, {double noiseRms = 0.003, Random? rng}) {
    final samples = duration.inMicroseconds * 16000 ~/ Duration.microsecondsPerSecond;
    final out = Float32List(samples);
    if (noiseRms <= 0) {
      return out;
    }
    final random = rng ?? Random(20261012);
    final amplitude = noiseRms * sqrt(3.0);
    for (var i = 0; i < samples; i++) {
      out[i] = (random.nextDouble() * 2 - 1) * amplitude;
    }
    return out;
  }

  /// 顺序拼接多段采样。
  static Float32List concat(Iterable<Float32List> parts) {
    final total = parts.fold<int>(0, (sum, part) => sum + part.length);
    final out = Float32List(total);
    var offset = 0;
    for (final part in parts) {
      out.setAll(offset, part);
      offset += part.length;
    }
    return out;
  }

  /// 把采样写成 16 kHz 单声道 PCM16 WAV（`wav` 包，经典 fmt 头）。
  static Future<String> writeWav({
    required Directory root,
    required String name,
    required Float32List samples,
  }) async {
    final channel = Float64List(samples.length);
    for (var i = 0; i < samples.length; i++) {
      channel[i] = samples[i];
    }
    final file = Wav([channel], 16000);
    final path = '${root.path}/$name.wav';
    await file.writeFile(path);
    return path;
  }

  /// 段内信号的 RMS（调试与断言辅助）。
  static double rms(Float32List samples) {
    var sum = 0.0;
    for (final s in samples) {
      sum += s * s;
    }
    return sqrt(sum / samples.length);
  }

  static void _run(String executable, List<String> args) {
    final result = Process.runSync(executable, args);
    if (result.exitCode != 0) {
      throw StateError('$executable 失败：${result.stderr}');
    }
  }
}
