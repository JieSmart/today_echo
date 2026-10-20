/// 电平归一化的纯逻辑测试：目标峰值、增益上限、不衰减与边界输入。
library;

import 'dart:typed_data';

import 'package:echo_speech/echo_speech.dart';
import 'package:flutter_test/flutter_test.dart';

double _peak(Float32List samples) {
  var peak = 0.0;
  for (final s in samples) {
    if (s.abs() > peak) peak = s.abs();
  }
  return peak;
}

void main() {
  group('normalizeLevel', () {
    test('按绝对峰值拉到 targetPeak', () {
      final input = Float32List.fromList([0.1, -0.05, 0.02]);
      final out = normalizeLevel(input, targetPeak: 0.9);
      expect(_peak(out), closeTo(0.9, 1e-6));
      expect(out[0], closeTo(0.9, 1e-6));
    });

    test('负峰值同样起作用', () {
      final out = normalizeLevel(Float32List.fromList([0.2, -0.4, 0.1]));
      expect(_peak(out), closeTo(0.9, 1e-6));
      expect(out[1], closeTo(-0.9, 1e-6));
    });

    test('增益上限生效：极小信号不会超过 maxGainDb', () {
      const peak = 1e-4;
      final out = normalizeLevel(Float32List.fromList([peak, -peak]), maxGainDb: 30);
      final maxGain = 31.622776601683793; // 10^(30/20)
      expect(_peak(out), closeTo(peak * maxGain, 1e-9));
      expect(_peak(out), lessThan(0.9));
    });

    test('增益上限放宽后可以拉满', () {
      final out = normalizeLevel(Float32List.fromList([0.001, -0.001]), maxGainDb: 60);
      expect(_peak(out), closeTo(0.9, 1e-6));
    });

    test('已高于 targetPeak 的正常录音不衰减', () {
      final input = Float32List.fromList([0.95, -0.8, 0.3]);
      final out = normalizeLevel(input);
      expect(out, input);
    });

    test('峰值恰好等于 targetPeak 时保持原样', () {
      final input = Float32List.fromList([0.9, -0.5]);
      expect(normalizeLevel(input), input);
    });

    test('峰值超过 1.0 时压到 targetPeak 以内防削波', () {
      final out = normalizeLevel(Float32List.fromList([1.8, -1.2]));
      expect(_peak(out), closeTo(0.9, 1e-6));
      expect(out[0], closeTo(0.9, 1e-6));
    });

    test('空数组原样返回', () {
      final input = Float32List(0);
      expect(normalizeLevel(input), isEmpty);
    });

    test('全零输入原样返回', () {
      final input = Float32List(8);
      final out = normalizeLevel(input);
      expect(out, everyElement(0));
      expect(out, input);
    });

    test('不修改入参数组', () {
      final input = Float32List.fromList([0.1, -0.05, 0.02]);
      final before = Float32List.fromList(input);
      final out = normalizeLevel(input);
      expect(out, isNot(same(input)), reason: '需要放大时应返回新数组');
      expect(input, before, reason: '入参数组必须保持原值');
    });

    test('不衰减路径也返回独立副本', () {
      final input = Float32List.fromList([0.95, -0.8]);
      expect(normalizeLevel(input), isNot(same(input)));
    });
  });
}
