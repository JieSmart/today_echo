/// 把 wav_io 读出的任意声道存储块降混为单声道 Float32List（多声道取平均）。
///
/// 供 [WavFileFrameSource] 与 `readMonoFloat` 共用。
library;

import 'dart:typed_data';

import 'package:wav_io/wav_io.dart';

/// 将一个存储块按声道取平均降混为单声道 float 采样（总是返回新数组）。
Float32List storageToMonoFloat(IWavSamplesStorage chunk) {
  final Float32Storage floatChunk = chunk.convertToFloat32(forceDuplication: true);
  final List<Float32List> channels = floatChunk.samplesData;
  if (channels.length == 1) {
    return Float32List.fromList(channels[0]);
  }
  final int n = floatChunk.samplesPerChannel;
  final Float32List out = Float32List(n);
  for (final Float32List channel in channels) {
    for (int i = 0; i < n; i++) {
      out[i] += channel[i];
    }
  }
  if (channels.length > 1) {
    final double scale = 1.0 / channels.length;
    for (int i = 0; i < n; i++) {
      out[i] *= scale;
    }
  }
  return out;
}
