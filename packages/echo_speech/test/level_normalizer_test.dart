/// 电平归一化的纯逻辑测试：典型语音响度、尖峰抗性、增益上限、不衰减与边界输入。
library;

import 'dart:typed_data';

import 'package:echo_speech/echo_speech.dart';
import 'package:flutter_test/flutter_test.dart';

double _rms(Float32List samples) {
  var sum = 0.0;
  for (final s in samples) {
    sum += s * s;
  }
  return sum / samples.length;
}

double _peak(Float32List samples) {
  var peak = 0.0;
  for (final s in samples) {
    if (s.abs() > peak) peak = s.abs();
  }
  return peak;
}

/// 合成一段「语音」：每帧振幅交替 [loud]/[quiet]，模拟有停顿的说话。
Float32List _speechLike(double loud, {int frames = 250, int frameSize = 320}) {
  final out = Float32List(frames * frameSize);
  for (var i = 0; i < out.length; i++) {
    out[i] = ((i ~/ frameSize) % 2 == 0 ? loud : loud / 6) * (i.isEven ? 1 : -1);
  }
  return out;
}

void main() {
  group('normalizeLevel', () {
    test('低电平语音被拉到工作电平（典型响度接近 targetRms）', () {
      final input = _speechLike(0.004);
      final out = normalizeLevel(input);
      // 每个 320 帧都是常量振幅，帧 RMS 即 |振幅|；放大后应接近 targetRms。
      final loudFrames = out.sublist(0, 320).map((v) => v.abs()).reduce((a, b) => a > b ? a : b);
      expect(loudFrames, closeTo(0.08, 0.02), reason: '响度帧应接近 targetRms=0.08');
    });

    test('单个孤立尖峰不吃掉增益', () {
      final input = _speechLike(0.004);
      input[1000] = 0.9; // 拍桌/爆音
      final out = normalizeLevel(input);
      // 尖峰被限幅，但语音帧仍被显著放大。
      expect(_peak(out), lessThanOrEqualTo(0.99 + 1e-6));
      final speechLevel = out.sublist(0, 320).map((v) => v.abs()).reduce((a, b) => a > b ? a : b);
      expect(speechLevel, greaterThan(0.02), reason: '语音应被放大，而不是被尖峰锁死在原电平');
    });

    test('增益上限生效：极小信号不会超过 maxGainDb', () {
      final input = _speechLike(1e-4);
      final out = normalizeLevel(input, maxGainDb: 30);
      final maxGain = 31.622776601683793; // 10^(30/20)
      expect(_peak(out), closeTo(1e-4 * maxGain, 1e-6));
    });

    test('已是工作电平或更响时不衰减', () {
      final input = _speechLike(0.3);
      final out = normalizeLevel(input);
      expect(_peak(out), closeTo(0.3, 1e-6));
    });

    test('过载输入压到 0.99 防削波', () {
      final input = _speechLike(1.8);
      final out = normalizeLevel(input);
      expect(_peak(out), closeTo(0.99, 1e-6));
    });

    test('近全静音（只有零星人声）不把底噪放大成满幅', () {
      // 2000 帧里只有 2 帧有人声——低于 minSpeechFraction，回退到 95 分位。
      final input = Float32List(2000 * 320);
      for (var i = 0; i < input.length; i++) {
        input[i] = (i.isEven ? 1 : -1) * 1e-5; // 极轻底噪
      }
      for (var i = 0; i < 640; i++) {
        input[i] = (i.isEven ? 1 : -1) * 0.02; // 两帧人声
      }
      final out = normalizeLevel(input);
      expect(_peak(out), lessThan(0.99), reason: '不应把整段拉到削波');
    });

    test('空数组原样返回', () {
      expect(normalizeLevel(Float32List(0)), isEmpty);
    });

    test('全零输入原样返回', () {
      final input = Float32List(640);
      final out = normalizeLevel(input);
      expect(out, everyElement(0));
    });

    test('含 NaN / Inf 的输入原样返回（不放大异常数据）', () {
      final input = Float32List.fromList([0.01, double.nan, 0.02]);
      final out = normalizeLevel(input);
      expect(out[1].isNaN, isTrue);
      expect(out[0], closeTo(0.01, 1e-6));
    });

    test('不修改入参数组', () {
      final input = _speechLike(0.004);
      final before = Float32List.fromList(input);
      final out = normalizeLevel(input);
      expect(out, isNot(same(input)));
      expect(input, before);
    });

    test('不衰减路径也返回独立副本', () {
      final input = _speechLike(0.3);
      expect(normalizeLevel(input), isNot(same(input)));
    });

    test('短于一个帧的输入也能处理（退化为整段 RMS）', () {
      final input = Float32List.fromList([0.01, -0.01, 0.01]);
      final out = normalizeLevel(input);
      expect(_peak(out), greaterThan(0.01));
    });

    test('_rms 辅助 sanity：归一化后典型响度确实提升', () {
      final input = _speechLike(0.004);
      final out = normalizeLevel(input);
      expect(_rms(out), greaterThan(_rms(input) * 4));
    });
  });
}
