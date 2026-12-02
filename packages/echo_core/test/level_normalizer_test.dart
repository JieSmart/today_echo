/// AdaptiveLevelNormalizer 的纯逻辑测试：远场人声、稳态噪声、底噪保护与
/// 片段复位。全部用合成帧驱动，不依赖原生库或真实麦克风。
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:echo_core/echo_core.dart';
import 'package:test/test.dart';

const _frameSize = 512;
const _sampleRate = 16000;

/// 一帧 [rms] 的正弦波（RMS 与采样率无关，按输入幅度计算）。
Float32List _sineFrame(double rms, {int n = _frameSize, double freq = 220, double phase = 0}) {
  final amplitude = rms * math.sqrt2;
  final out = Float32List(n);
  for (var i = 0; i < n; i++) {
    out[i] = amplitude * math.sin(phase + 2 * math.pi * freq * i / _sampleRate);
  }
  return out;
}

/// 语音包络：逐帧振幅起伏（真实语音的轻重音节），用来区分稳态噪声。
const _speechEnvelope = [1.0, 0.6, 0.9, 0.7, 0.8, 0.55];

Float32List _speechFrame(double rms, int index) {
  final scale = _speechEnvelope[index % _speechEnvelope.length];
  return _sineFrame(rms * scale, freq: 180 + (index % 5) * 40);
}

double _rmsOf(Float32List samples) {
  var sum = 0.0;
  for (final v in samples) {
    sum += v * v;
  }
  return samples.isEmpty ? 0 : math.sqrt(sum / samples.length);
}

/// 先喂一段稳态底噪，让底噪/历史进入工作状态。
void _primeNoise(AdaptiveLevelNormalizer n, double rms, {int frames = 70}) {
  final frame = _sineFrame(rms);
  for (var i = 0; i < frames; i++) {
    final result = n.process(frame, vadSpeech: false);
    expect(result.isSpeech, isFalse, reason: '稳态底噪第 $i 帧不应判人声');
  }
}

void main() {
  group('远场人声判定', () {
    for (final (label, rms, floorRms) in [
      ('-30 dBFS', 0.0316, 0.003),
      ('-40 dBFS', 0.01, 0.0015),
    ]) {
      test('$label 语音在 VAD 沉默时仍可判人声并放大', () {
        final n = AdaptiveLevelNormalizer(noiseFloorDbfs: 20 * math.log(floorRms) / math.ln10);
        _primeNoise(n, floorRms);
        expect(n.isStationary, isTrue);

        var speechFrames = 0;
        for (var i = 0; i < 20; i++) {
          final result = n.process(_speechFrame(rms, i), vadSpeech: false);
          if (result.isSpeech) speechFrames++;
        }
        expect(speechFrames, greaterThan(15), reason: '$label 应被能量回退判为人声');
        expect(n.currentGain, greaterThan(2.0), reason: '$label 应获得放大');
      });
    }

    test('vadEnergyFallback=false 时只信 VAD（旧行为回退）', () {
      final n = AdaptiveLevelNormalizer(energyFallback: false, noiseFloorDbfs: -50.5);
      _primeNoise(n, 0.003);
      final result = n.process(_speechFrame(0.01, 0), vadSpeech: false);
      expect(result.isSpeech, isFalse);
      expect(result.gain, 1.0);
    });
  });

  group('底噪保护', () {
    test('底噪 0.003 下轻声（约 -36 dBFS）增益 > 4', () {
      final n = AdaptiveLevelNormalizer(noiseFloorDbfs: -50.5); // 0.00316
      _primeNoise(n, 0.003);
      final beforeFloor = n.noiseFloorRms;
      for (var i = 0; i < 12; i++) {
        n.process(_speechFrame(0.015, i), vadSpeech: false);
      }
      expect(n.currentGain, greaterThan(4.0));
      expect(n.noiseFloorRms, closeTo(beforeFloor, beforeFloor * 0.25));
    });

    test('轻声不抬高底噪：连续轻声后底噪仍在原量级', () {
      final n = AdaptiveLevelNormalizer(noiseFloorDbfs: -50.5);
      _primeNoise(n, 0.003);
      final floorBefore = n.noiseFloorRms;
      for (var i = 0; i < 80; i++) {
        n.process(_speechFrame(0.012, i), vadSpeech: false);
      }
      expect(n.noiseFloorRms, lessThan(floorBefore * 1.1));
    });

    test('恒稳态噪声 10 秒不累计语音、增益保持 1', () {
      final n = AdaptiveLevelNormalizer(noiseFloorDbfs: -70);
      final noise = _sineFrame(0.006);
      for (var i = 0; i < _sampleRate * 10 ~/ _frameSize; i++) {
        final result = n.process(noise, vadSpeech: false);
        expect(result.isSpeech, isFalse, reason: '稳态噪声第 $i 帧不应判人声');
      }
      expect(n.isStationary, isTrue);
      expect(n.currentGain, 1.0);
    });

    test('稳态噪声后正常说话 0.3 秒内恢复增益', () {
      final n = AdaptiveLevelNormalizer(noiseFloorDbfs: -50.5);
      _primeNoise(n, 0.006);
      // 稳态 0.006 噪声持续到确认；再突然正常说话。
      for (var i = 0; i < 10; i++) {
        n.process(_sineFrame(0.006), vadSpeech: false);
      }
      final framesIn300ms = (_sampleRate * 0.3 / _frameSize).floor(); // ≈9 帧
      for (var i = 0; i < framesIn300ms; i++) {
        n.process(_speechFrame(0.03, i), vadSpeech: false);
      }
      expect(n.currentGain, greaterThan(2.0), reason: '0.3 秒内应恢复放大');
      final out = n.process(_speechFrame(0.03, framesIn300ms), vadSpeech: false);
      expect(_rmsOf(out.samples), greaterThan(0.02));
    });
  });

  group('复位边界', () {
    test('resetSegment 复位增益与稳态历史、保留底噪', () {
      final n = AdaptiveLevelNormalizer(noiseFloorDbfs: -50.5);
      _primeNoise(n, 0.003);
      for (var i = 0; i < 10; i++) {
        n.process(_speechFrame(0.01, i), vadSpeech: false);
      }
      expect(n.currentGain, greaterThan(2.0));
      final floor = n.noiseFloorRms;

      n.resetSegment();
      expect(n.currentGain, 1.0);
      expect(n.isStationary, isFalse);
      expect(n.noiseFloorRms, closeTo(floor, 1e-9));
    });

    test('reset 全量复位底噪', () {
      final n = AdaptiveLevelNormalizer(noiseFloorDbfs: -50.5);
      _primeNoise(n, 0.01);
      n.reset();
      expect(n.noiseFloorRms, closeTo(math.pow(10, -50.5 / 20), 1e-9));
      expect(n.currentGain, 1.0);
    });
  });
}
