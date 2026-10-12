/// WAV 读取工具：把磁盘上的 WAV 文件读成单声道 Float32List。
///
/// 供其他模块与测试使用；支持 wav_io 能解析的全部位深（PCM8/16/24/32、
/// float32/float64），多声道自动取平均降混。
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:wav_io/wav_io.dart';
import 'package:wav_io/wav_reader.dart';

import 'mono_mixer.dart';

/// 读取 WAV 文件为单声道采样与采样率（不校验采样率，调用方按需检查）。
({Float32List samples, int sampleRate}) readMonoWav(String path) {
  final WavReader reader = WavReader(File(path).openSync());
  try {
    final List<Float32List> chunks = <Float32List>[];
    int total = 0;
    while (true) {
      final IWavSamplesStorage? chunk = reader.read(8192);
      if (chunk == null) {
        break;
      }
      final Float32List mono = storageToMonoFloat(chunk);
      chunks.add(mono);
      total += mono.length;
    }
    final Float32List out = Float32List(total);
    int offset = 0;
    for (final Float32List chunk in chunks) {
      out.setRange(offset, offset + chunk.length, chunk);
      offset += chunk.length;
    }
    return (samples: out, sampleRate: reader.format.sampleRate);
  } finally {
    reader.close();
  }
}

/// 读取 WAV 文件为单声道 Float32List（不需要采样率时的便捷形式）。
Float32List readMonoFloat(String path) => readMonoWav(path).samples;
