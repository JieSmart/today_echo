/// WavFileFrameSource 的单元测试：分块数量、总样本守恒、内容一致、
/// 非 16 kHz 报错、PCM16 与 float32、多声道降混、stop 行为、realtime 节奏。
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:echo_audio/echo_audio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/wav_fixtures.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('echo_audio_test');
  });

  tearDown(() async {
    await tempDir.delete(recursive: true);
  });

  group('WavFileFrameSource', () {
    test('按 blockSize 分块，总样本守恒，内容一致（PCM16）', () async {
      final Float32List samples = patternSamples(5000); // 3*1600 + 200
      final String path = createWavFixture('${tempDir.path}/a.wav', samples: samples);

      final WavFileFrameSource source = WavFileFrameSource(path, blockSize: 1600);
      expect(source.sampleRate, 16000);
      final Stream<Float32List> stream = await source.start();

      final List<Float32List> chunks = await stream.toList();
      expect(chunks.map((e) => e.length).toList(), <int>[1600, 1600, 1600, 200]);

      final Float32List all = Float32List(5000);
      int offset = 0;
      for (final Float32List chunk in chunks) {
        all.setRange(offset, offset + chunk.length, chunk);
        offset += chunk.length;
      }
      expect(offset, samples.length);
      // PCM16 量化误差在 1/32768 以内。
      for (int i = 0; i < samples.length; i++) {
        expect(all[i], closeTo(samples[i], 1.5 / 32767));
      }
    });

    test('恰好整除时块数正确（2 块）', () async {
      final Float32List samples = patternSamples(3200);
      final String path = createWavFixture('${tempDir.path}/b.wav', samples: samples);
      final WavFileFrameSource source = WavFileFrameSource(path, blockSize: 1600);
      final List<Float32List> chunks = await (await source.start()).toList();
      expect(chunks, hasLength(2));
      expect(chunks[0].length + chunks[1].length, 3200);
    });

    test('读取 float32 WAV', () async {
      final Float32List samples = patternSamples(1234);
      final String path = createWavFixture(
        '${tempDir.path}/c.wav',
        samples: samples,
        float32: true,
      );
      final WavFileFrameSource source = WavFileFrameSource(path, blockSize: 700);
      final List<Float32List> chunks = await (await source.start()).toList();
      final int total = chunks.fold<int>(0, (sum, e) => sum + e.length);
      expect(total, 1234);
      final Float32List all = Float32List(1234);
      int offset = 0;
      for (final Float32List chunk in chunks) {
        all.setRange(offset, offset + chunk.length, chunk);
        offset += chunk.length;
      }
      for (int i = 0; i < samples.length; i++) {
        expect(all[i], closeTo(samples[i], 1e-6));
      }
    });

    test('多声道自动取平均降混为单声道', () async {
      final Float32List samples = Float32List.fromList(<double>[1.0, -0.5, 0.25]);
      final String path = createWavFixture('${tempDir.path}/d.wav', samples: samples, channels: 2);
      final WavFileFrameSource source = WavFileFrameSource(path);
      final List<Float32List> chunks = await (await source.start()).toList();
      final Float32List all = chunks.fold<Float32List>(
        Float32List(0),
        (acc, e) => Float32List.fromList(<double>[...acc, ...e]),
      );
      expect(all.length, 3);
      expect(all[0], closeTo(1.0, 1.5 / 32767));
      expect(all[1], closeTo(-0.5, 1.5 / 32767));
      expect(all[2], closeTo(0.25, 1.5 / 32767));
    });

    test('采样率不是 16 kHz 时 start 抛出明确错误', () async {
      final String path = createWavFixture(
        '${tempDir.path}/e.wav',
        samples: patternSamples(100),
        sampleRate: 44100,
      );
      final WavFileFrameSource source = WavFileFrameSource(path);
      await expectLater(
        source.start(),
        throwsA(
          isA<ArgumentError>().having((ArgumentError e) => e.message, 'message', contains('44100')),
        ),
      );
    });

    test('文件不存在时 start 抛出 FileSystemException', () async {
      final WavFileFrameSource source = WavFileFrameSource('${tempDir.path}/missing.wav');
      await expectLater(source.start(), throwsA(isA<FileSystemException>()));
    });

    test('文件读完流自然结束，之后可重新 start 从头再读', () async {
      final Float32List samples = patternSamples(100);
      final String path = createWavFixture('${tempDir.path}/f.wav', samples: samples);
      final WavFileFrameSource source = WavFileFrameSource(path);
      final List<Float32List> first = await (await source.start()).toList();
      final List<Float32List> second = await (await source.start()).toList();
      expect(first.single.length, 100);
      expect(second.single.length, 100);
    });

    test('stop 之后流尽快结束', () async {
      final String path = createWavFixture('${tempDir.path}/g.wav', samples: patternSamples(5000));
      final WavFileFrameSource source = WavFileFrameSource(path, blockSize: 1600);
      final StreamIterator<Float32List> iterator = StreamIterator<Float32List>(
        await source.start(),
      );

      expect(await iterator.moveNext(), isTrue);
      await source.stop();
      // 当前块之后不再有新块。
      expect(await iterator.moveNext(), isFalse);
      await iterator.cancel();
    });

    test('推送进行中重复 start 抛 StateError', () async {
      final String path = createWavFixture(
        '${tempDir.path}/dup.wav',
        samples: patternSamples(5000),
      );
      final WavFileFrameSource source = WavFileFrameSource(path, blockSize: 1600, realtime: true);
      final StreamIterator<Float32List> iterator = StreamIterator<Float32List>(
        await source.start(),
      );
      expect(await iterator.moveNext(), isTrue); // 泵已启动、_running 置位

      await expectLater(source.start(), throwsStateError);

      await source.stop();
      await iterator.cancel();
    });

    test('损坏文件（非 WAV）start 抛 FormatException', () async {
      final String path = '${tempDir.path}/broken.wav';
      File(path).writeAsBytesSync(<int>[1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14]);
      final WavFileFrameSource source = WavFileFrameSource(path);
      await expectLater(source.start(), throwsFormatException);
      // 失败后未占用：可以再 start（同样失败但不抛别的错）。
      await expectLater(source.start(), throwsFormatException);
    });

    test('realtime 模式按真实时间节奏推送', () async {
      final String path = createWavFixture(
        '${tempDir.path}/h.wav',
        samples: patternSamples(4800), // 3 块 x 100 ms
      );
      final WavFileFrameSource source = WavFileFrameSource(path, blockSize: 1600, realtime: true);
      final Stopwatch clock = Stopwatch()..start();
      final List<Float32List> chunks = await (await source.start()).toList();
      clock.stop();

      expect(chunks, hasLength(3));
      // 3 x 100 ms，留出调度余量；太快说明没按节奏推。
      expect(clock.elapsed.inMilliseconds, greaterThanOrEqualTo(280));
      expect(clock.elapsed.inMilliseconds, lessThan(2000));
    });
  });
}
