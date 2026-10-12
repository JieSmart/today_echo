/// WAV 文件输入源：把 16 kHz 单声道 WAV 按固定块大小推成采样流。
///
/// 用于测试与智能体自动化验收：与 [MicFrameSource] 互换实现同一
/// [AudioFrameSource] 契约。支持 PCM16 与 float32（其余位深经 wav_io
/// 转换后同样可读），多声道自动取平均降混；采样率不是 16 kHz 时在
/// [start] 抛出 ArgumentError（未做重采样：Dart 侧没有可靠的成熟重采样
/// 库，宁可直接报错也不静默降质）。`realtime` 模式按真实时间节奏推送，
/// 用于近似真实录音节奏的联调。
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

// 临时措施：直接引用契约文件而非 echo_core 的伞形导出——当前分支上 echo_core
// 的领域模型（models/）仍在并行开发，伞形导出暂时不可编译；契约本身是稳定
// 的。等 echo_core 模型合入后应改回伞形导出（详见汇报）。
// ignore: implementation_imports
import 'package:echo_core/src/contracts/audio.dart';
import 'package:wav_io/wav_io.dart';
import 'package:wav_io/wav_reader.dart';

import 'mono_mixer.dart';

/// 从 WAV 文件读取的 [AudioFrameSource]。
final class WavFileFrameSource implements AudioFrameSource {
  /// [path] 为 16 kHz WAV 文件；[blockSize] 为每次推送的采样数
  /// （默认 1600 = 100 ms）；[realtime] 为 true 时按真实时间节奏推送。
  WavFileFrameSource(this.path, {this.blockSize = 1600, this.realtime = false})
    : assert(blockSize > 0, 'blockSize 必须为正');

  /// 契约要求的采样率。
  static const int expectedSampleRate = 16000;

  /// WAV 文件路径。
  final String path;

  /// 每次推送的采样数（帧）。
  final int blockSize;

  /// 是否按真实时间节奏推送。
  final bool realtime;

  bool _running = false;
  bool _stopped = false;

  @override
  int get sampleRate => expectedSampleRate;

  @override
  Future<Stream<Float32List>> start() async {
    if (_running) {
      throw StateError('WavFileFrameSource 已在推送中，重复 start 前须先 stop');
    }
    final RandomAccessFile file = File(path).openSync();
    final WavReader reader;
    try {
      reader = WavReader(file);
    } catch (_) {
      file.closeSync();
      rethrow;
    }
    final int actualRate = reader.format.sampleRate;
    if (actualRate != expectedSampleRate) {
      reader.close();
      throw ArgumentError(
        'WAV 采样率为 $actualRate Hz，本模块只接受 $expectedSampleRate Hz'
        '（未实现重采样，请先离线转换）: $path',
      );
    }
    _running = true;
    _stopped = false;
    return _pump(reader);
  }

  /// 停止推送：采样流在当前块之后尽快结束（realtime 模式下最多再等一个块）。
  @override
  Future<void> stop() async {
    _stopped = true;
  }

  Stream<Float32List> _pump(WavReader reader) async* {
    final Stopwatch? clock = realtime ? (Stopwatch()..start()) : null;
    int pushedSamples = 0;
    try {
      while (!_stopped) {
        final IWavSamplesStorage? chunk = reader.read(blockSize);
        if (chunk == null) {
          break;
        }
        final Float32List samples = storageToMonoFloat(chunk);
        pushedSamples += samples.length;
        yield samples;
        if (clock != null) {
          // 目标时刻 = 已推送总时长；落后于实时则等待，领先则立即推送。
          final int targetMicros =
              pushedSamples * Duration.microsecondsPerSecond ~/ reader.format.sampleRate;
          final int lateMicros = targetMicros - clock.elapsed.inMicroseconds;
          if (lateMicros > 1000) {
            await Future<void>.delayed(Duration(microseconds: lateMicros));
          }
        }
      }
    } finally {
      reader.close();
      _running = false;
    }
  }
}
