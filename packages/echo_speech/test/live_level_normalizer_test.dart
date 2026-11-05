/// StreamingLevelNormalizer 的纯逻辑测试：合成立方波帧驱动，不依赖原生库。
///
/// 验证点对齐设计动机：轻声输入拉到工作电平、正常电平不衰减、近静音不放大、
/// 爆音削顶且不压死后续增益。真实时序里先有一段环境噪声（底噪估计先收敛），
/// 再开口说话——测试同样先喂噪声帧。
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:echo_speech/echo_speech.dart';
import 'package:flutter_test/flutter_test.dart';

/// 512 采样（32ms @16 kHz）的正弦帧，[amplitude] 使 RMS ≈ amplitude/√2。
Float32List sineFrame(double amplitude, {int n = 512, double freq = 250}) {
  final out = Float32List(n);
  for (var i = 0; i < n; i++) {
    out[i] = amplitude * math.sin(2 * math.pi * freq * i / 16000);
  }
  return out;
}

double rmsOf(Float32List samples) {
  var sum = 0.0;
  for (final v in samples) {
    sum += v * v;
  }
  return math.sqrt(sum / samples.length);
}

/// 开口前的环境噪声帧（RMS ≈ 0.0005，约 −66 dBFS）。
Float32List noiseFrame() => sineFrame(0.0007, freq: 1000);

void main() {
  group('StreamingLevelNormalizer', () {
    test('正常电平不衰减：轻推到目标后稳定，不压小', () {
      final n = StreamingLevelNormalizer();
      // RMS ≈ 0.071，略低于目标 0.08：增益只允许 ≤1.2，不得反着压小。
      for (var i = 0; i < 10; i++) {
        n.process(noiseFrame());
      }
      final frame = sineFrame(0.1);
      Float32List out = Float32List(0);
      for (var i = 0; i < 50; i++) {
        out = n.process(frame);
        expect(rmsOf(out), greaterThanOrEqualTo(rmsOf(frame) - 1e-6), reason: '第 $i 帧');
      }
      expect(rmsOf(out), lessThan(0.085));
      expect(n.gain, lessThan(1.3));
    });

    test('轻声输入逐帧拉到工作电平', () {
      final n = StreamingLevelNormalizer();
      for (var i = 0; i < 30; i++) {
        n.process(noiseFrame());
      }
      final quiet = sineFrame(0.0141); // RMS ≈ 0.01
      Float32List out = Float32List(0);
      for (var i = 0; i < 60; i++) {
        out = n.process(quiet);
      }
      // 目标 RMS 0.08：持续轻声收敛后输出应落在工作区间。
      expect(rmsOf(out), greaterThan(0.05));
      expect(rmsOf(out), lessThan(0.12));
      expect(n.gain, closeTo(8.0, 1.5));
    });

    test('近静音输入不放大成噪声', () {
      final n = StreamingLevelNormalizer();
      final silence = Float32List(512);
      for (var i = 0; i < 200; i++) {
        final out = n.process(silence);
        expect(out, same(silence), reason: '第 $i 帧：无语音证据不得改写输入');
      }
      expect(n.gain, 1.0);
    });

    test('孤立爆音被削顶，且不压死轻声增益', () {
      final n = StreamingLevelNormalizer();
      for (var i = 0; i < 30; i++) {
        n.process(noiseFrame());
      }
      final quiet = sineFrame(0.0141);
      for (var i = 0; i < 60; i++) {
        n.process(quiet);
      }
      final gainBefore = n.gain;

      // 一帧爆音：峰值超出削顶阈。
      final spiked = n.process(sineFrame(1.2));
      for (final v in spiked) {
        expect(v.abs(), lessThanOrEqualTo(0.99 + 1e-5), reason: 'Float32 量化留 1e-5 余量');
      }

      // 攻击限速：爆音只把估计抬 1.5 倍，增益回撤有限，轻声段落很快恢复。
      final after = n.process(quiet);
      expect(n.gain, greaterThan(gainBefore * 0.4));
      expect(rmsOf(after), greaterThan(0.03));
    });

    test('持续变响的语音增益能跟上下调', () {
      final n = StreamingLevelNormalizer();
      for (var i = 0; i < 10; i++) {
        n.process(noiseFrame());
      }
      for (var i = 0; i < 30; i++) {
        n.process(sineFrame(0.0141));
      }
      // 突然正常音量说话：约 10 帧（0.3s）内增益应回落到不再削顶的程度。
      Float32List out = Float32List(0);
      for (var i = 0; i < 20; i++) {
        out = n.process(sineFrame(0.3)); // RMS ≈ 0.21，高于目标
      }
      expect(n.gain, closeTo(1.0, 0.15));
      // 只放大不衰减：响语音不允许被压小。
      expect(rmsOf(out), greaterThanOrEqualTo(0.2));
    });

    test('空帧与含 NaN 的输入原样返回', () {
      final n = StreamingLevelNormalizer();
      expect(n.process(Float32List(0)), isEmpty);
      final bad = Float32List.fromList([double.nan, 0.1, 0.2]);
      expect(n.process(bad), same(bad));
    });
  });
}
