/// 测试辅助：用 wav_io 生成各种规格的 WAV 夹具文件。
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:wav_io/wav_io.dart';
import 'package:wav_io/wav_writer.dart';

/// 创建 16 位或 float32 的单声道/多声道 WAV 文件，[samples] 复制到每个声道。
String createWavFixture(
  String path, {
  required Float32List samples,
  int sampleRate = 16000,
  int channels = 1,
  bool float32 = false,
}) {
  final RandomAccessFile file = File(path).openSync(mode: FileMode.write);
  final WavFormat format;
  final IWavSamplesStorage storage;
  if (float32) {
    format = WavFormat(channels, sampleRate, 4 * channels, 32, 32, FormatType.float32);
    final Float32Storage floatStorage = Float32Storage(samples.length, channels);
    for (final Float32List channel in floatStorage.samplesData) {
      channel.setAll(0, samples);
    }
    storage = floatStorage;
  } else {
    format = WavFormat(
      channels,
      sampleRate,
      2 * channels,
      16,
      16,
      FormatType.pcm16,
      channelMask: channels == 1 ? SPEAKER_FRONT_CENTER : 0,
    );
    final Int16Storage intStorage = Int16Storage(samples.length, channels);
    for (final Int16List channel in intStorage.samplesData) {
      for (int i = 0; i < samples.length; i++) {
        int v = (samples[i] * 32767.0).round();
        if (v > 32767) {
          v = 32767;
        } else if (v < -32768) {
          v = -32768;
        }
        channel[i] = v;
      }
    }
    storage = intStorage;
  }
  final WavWriter writer = WavWriter(
    file,
    format,
    float32 ? StorageType.float32 : StorageType.int16,
  );
  writer.write(storage);
  writer.close();
  return path;
}

/// 生成确定性采样：i -> sin 波与锯齿叠加，取值在 [-1, 1]。
Float32List patternSamples(int count) {
  final Float32List out = Float32List(count);
  for (int i = 0; i < count; i++) {
    out[i] = ((i % 400) / 400.0) * 2.0 - 1.0;
  }
  return out;
}
