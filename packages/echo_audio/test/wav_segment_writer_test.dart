/// WavSegmentWriter / repairWav / readMonoFloat 的测试。
///
/// 产物一律用另一个库（`wav` 包）读回验证：样本数精确、内容一致；
/// repairWav 修复手工构造的「崩溃遗留」文件。
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:echo_audio/echo_audio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wav/wav.dart' as wav;
import 'package:wav_io/wav_io.dart';
import 'package:wav_io/wav_writer.dart';

import 'fixtures/wav_fixtures.dart';

/// 用 wav 包读回文件：返回（单声道样本, 采样率）。
Future<(Float64List, int)> readBack(String path) async {
  final wav.Wav file = await wav.Wav.readFile(path);
  expect(file.channels, hasLength(1), reason: '产物应为单声道');
  return (file.channels.single, file.samplesPerSecond);
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('echo_audio_test');
  });

  tearDown(() async {
    await tempDir.delete(recursive: true);
  });

  WavSegmentWriter writerAtPath(String root, DateTime now) {
    return WavSegmentWriter(root, now: () => now);
  }

  group('WavSegmentWriter', () {
    test('目录自动创建且文件名符合 <root>/raw/YYYY-MM-DD/<id>.wav', () async {
      final String path = await writerAtPath(
        tempDir.path,
        DateTime(2026, 10, 12, 9, 30),
      ).open('rec-001');
      final String expected = '${tempDir.path}/raw/2026-10-12/rec-001.wav';
      expect(path, expected);
      expect(File(path).existsSync(), isTrue);
    });

    test('写出经典 PCM 头（fmt 块 16 字节），sherpa-onnx 等只认基础格式的读取器可解析', () async {
      final WavSegmentWriter writer = writerAtPath(tempDir.path, DateTime(2026));
      final String path = await writer.open('rec-fmt');
      await writer.write(patternSamples(1600));
      await writer.closeAndTruncate(800);
      final ByteData bytes = ByteData.sublistView(File(path).readAsBytesSync());
      expect(String.fromCharCodes(bytes.buffer.asUint8List(12, 4)), 'fmt ');
      expect(bytes.getUint32(16, Endian.little), 16, reason: 'fmt 块大小');
      expect(bytes.getUint16(20, Endian.little), 1, reason: 'WAVE_FORMAT_PCM');
    });

    test('月份与日期补零', () async {
      final String path = await writerAtPath(tempDir.path, DateTime(2026, 1, 2)).open('rec-002');
      expect(path, '${tempDir.path}/raw/2026-01-02/rec-002.wav');
    });

    test('多次 write 后整体读回：样本数精确、内容一致', () async {
      final WavSegmentWriter writer = writerAtPath(tempDir.path, DateTime(2026));
      final String path = await writer.open('rec-003');

      final Float32List part1 = patternSamples(1600);
      final Float32List part2 = patternSamples(333);
      await writer.write(part1);
      await writer.write(part2);
      expect(writer.writtenSamples, 1933);
      await writer.closeAndTruncate(1933);

      final (Float64List samples, int rate) = await readBack(path);
      expect(rate, 16000);
      expect(samples.length, 1933);
      final Float32List expected = Float32List.fromList(<double>[...part1, ...part2]);
      for (int i = 0; i < expected.length; i++) {
        expect(samples[i], closeTo(expected[i], 1.5 / 32767));
      }
    });

    test('写到一半磁盘满：写入报错，半成品头可被 repairWav 修复且不虚报长度', () async {
      late RandomAccessFile raf;
      final WavSegmentWriter writer = WavSegmentWriter(
        tempDir.path,
        now: () => DateTime(2026),
        writerFactory: (file) {
          raf = file;
          return _DiskFullAfterOneWrite(file);
        },
      );
      final String path = await writer.open('rec-disk-full');

      // 第一块成功落盘，第二块模拟 ENOSPC。
      await writer.write(patternSamples(100));
      await expectLater(writer.write(patternSamples(200)), throwsA(isA<FileSystemException>()));
      expect(writer.writtenSamples, 100); // 失败的那次不计入已写样本

      // 进程/写盘器来不及正常 close：手动释放句柄，模拟崩溃遗留。
      await raf.close();
      final Uint8List broken = File(path).readAsBytesSync();
      final int dataOffset = findDataChunkOffset(broken);
      expect(
        ByteData.sublistView(broken).getUint32(dataOffset - 4, Endian.little),
        0,
        reason: '未 close 时 data 大小应保持 0，不能虚报未落盘的数据',
      );

      await repairWav(path);

      final Uint8List repaired = File(path).readAsBytesSync();
      final int repairedDataOffset = findDataChunkOffset(repaired);
      expect(
        ByteData.sublistView(repaired).getUint32(repairedDataOffset - 4, Endian.little),
        100 * 2,
      );
      final (Float64List samples, int rate) = await readBack(path);
      expect(rate, 16000);
      expect(samples.length, 100);
    });

    test('closeAndTruncate 只保留前 keepSamples 个样本', () async {
      final WavSegmentWriter writer = writerAtPath(tempDir.path, DateTime(2026));
      final String path = await writer.open('rec-004');
      final Float32List samples = patternSamples(5000);
      await writer.write(samples);
      await writer.closeAndTruncate(1234);

      final (Float64List kept, int rate) = await readBack(path);
      expect(rate, 16000);
      expect(kept.length, 1234); // 样本数精确
      for (int i = 0; i < 1234; i++) {
        expect(kept[i], closeTo(samples[i], 1.5 / 32767));
      }
      // 文件体积应显著小于截断前。
      expect(File(path).lengthSync(), lessThan(80 + 1234 * 2 + 8));
    });

    test('keepSamples 大于已写数时保留全部', () async {
      final WavSegmentWriter writer = writerAtPath(tempDir.path, DateTime(2026));
      final String path = await writer.open('rec-005');
      final Float32List samples = patternSamples(300);
      await writer.write(samples);
      await writer.closeAndTruncate(99999);

      final (Float64List kept, _) = await readBack(path);
      expect(kept.length, 300);
      for (int i = 0; i < 300; i++) {
        expect(kept[i], closeTo(samples[i], 1.5 / 32767));
      }
    });

    test('keepSamples 为 0 时得到只有有效头的空文件', () async {
      final WavSegmentWriter writer = writerAtPath(tempDir.path, DateTime(2026));
      final String path = await writer.open('rec-006');
      await writer.write(patternSamples(100));
      await writer.closeAndTruncate(0);

      final (Float64List kept, _) = await readBack(path);
      expect(kept, isEmpty);
    });

    test('空 write 是安全的（不产生数据也不出错）', () async {
      final WavSegmentWriter writer = writerAtPath(tempDir.path, DateTime(2026));
      final String path = await writer.open('rec-007');
      await writer.write(Float32List(0));
      await writer.write(patternSamples(10));
      await writer.closeAndTruncate(10);
      final (Float64List kept, _) = await readBack(path);
      expect(kept.length, 10);
    });

    test('write 满幅值对称量化', () async {
      final WavSegmentWriter writer = writerAtPath(tempDir.path, DateTime(2026));
      final String path = await writer.open('rec-008');
      await writer.write(Float32List.fromList(<double>[1.0, -1.0, 0.0, 0.5]));
      await writer.closeAndTruncate(4);
      // 直接检查磁盘上的 int16：+1 -> 32767，-1 -> -32767。
      final Uint8List bytes = File(path).readAsBytesSync();
      final int dataOffset = findDataChunkOffset(bytes);
      final ByteData view = ByteData.sublistView(bytes, dataOffset);
      expect(view.getInt16(0, Endian.little), 32767);
      expect(view.getInt16(2, Endian.little), -32767);
      expect(view.getInt16(4, Endian.little), 0);
      expect(view.getInt16(6, Endian.little), 16384); // round(0.5*32767)
    });

    test('open 之前 write 抛 StateError，重复 open 抛 StateError', () async {
      final WavSegmentWriter writer = writerAtPath(tempDir.path, DateTime(2026));
      await expectLater(writer.write(patternSamples(10)), throwsStateError);

      await writer.open('rec-009');
      await expectLater(writer.open('rec-010'), throwsStateError);
      await writer.closeAndTruncate(0);
    });

    test('closeAndTruncate 之后再 write / 再 close 抛 StateError', () async {
      final WavSegmentWriter writer = writerAtPath(tempDir.path, DateTime(2026));
      await writer.open('rec-guard');
      await writer.write(patternSamples(100));
      await writer.closeAndTruncate(50);

      await expectLater(writer.write(patternSamples(10)), throwsStateError);
      await expectLater(writer.closeAndTruncate(10), throwsStateError);
    });

    test('closeAndTruncate 负数 clamp 到 0', () async {
      final WavSegmentWriter writer = writerAtPath(tempDir.path, DateTime(2026));
      final String path = await writer.open('rec-negative');
      await writer.write(patternSamples(100));
      await writer.closeAndTruncate(-1);

      final (Float64List kept, _) = await readBack(path);
      expect(kept, isEmpty);
    });

    test('closeAndTruncate 之后可以再次 open（新文件从零计数）', () async {
      final WavSegmentWriter writer = writerAtPath(tempDir.path, DateTime(2026));
      final String p1 = await writer.open('rec-011');
      await writer.write(patternSamples(100));
      await writer.closeAndTruncate(100);

      final String p2 = await writer.open('rec-012');
      expect(writer.writtenSamples, 0);
      await writer.write(patternSamples(50));
      await writer.closeAndTruncate(50);

      final (Float64List a, _) = await readBack(p1);
      final (Float64List b, _) = await readBack(p2);
      expect(a.length, 100);
      expect(b.length, 50);
    });
  });

  group('repairWav', () {
    /// 构造「崩溃遗留」文件：完整头（大小字段为 0）+ 数据，不收尾。
    String makeCrashedWav(String path, Float32List samples) {
      final RandomAccessFile file = File(path).openSync(mode: FileMode.write);
      final ByteData header = writeWavHeader(
        WavFormat(1, 16000, 2, 16, 16, FormatType.pcm16),
        StorageType.int16,
        0, // 崩溃时头里的大小字段还是 0。
      );
      file.writeFromSync(header.buffer.asUint8List(header.offsetInBytes, header.lengthInBytes));
      final Int16Storage storage = floatToInt16Storage(samples);
      final ByteData data = ByteData(samples.length * 2);
      storage.writeStorage(data, Endian.little, 2);
      file.writeFromSync(data.buffer.asUint8List());
      file.closeSync();
      return path;
    }

    test('修复大小字段为 0 的崩溃遗留文件', () async {
      final Float32List samples = patternSamples(777);
      final String path = makeCrashedWav('${tempDir.path}/crash.wav', samples);

      await repairWav(path);

      final (Float64List repaired, int rate) = await readBack(path);
      expect(rate, 16000);
      expect(repaired.length, 777);
      for (int i = 0; i < samples.length; i++) {
        expect(repaired[i], closeTo(samples[i], 1.5 / 32767));
      }
    });

    test('数据末尾奇数字节按 2 字节对齐截掉', () async {
      final String path = makeCrashedWav('${tempDir.path}/odd.wav', patternSamples(10));
      final File file = File(path);
      // 模拟崩溃时最后半个采样落盘：追加 1 个字节。
      final RandomAccessFile appender = file.openSync(mode: FileMode.append);
      appender.writeFromSync(<int>[0xAA]);
      appender.closeSync();

      await repairWav(path);
      final (Float64List repaired, _) = await readBack(path);
      expect(repaired.length, 10); // 奇数字节不计入样本。
    });

    test('正常文件修复后内容不变', () async {
      final String path = createWavFixture('${tempDir.path}/ok.wav', samples: patternSamples(256));
      final Uint8List before = File(path).readAsBytesSync();
      await repairWav(path);
      expect(File(path).readAsBytesSync(), before);
    });

    test('缺 data 块头的文件抛 FormatException', () async {
      final String path = '${tempDir.path}/no-data.wav';
      final ByteData header = writeWavHeader(
        WavFormat(1, 16000, 2, 16, 16, FormatType.pcm16),
        StorageType.int16,
        0,
      );
      // 只留 RIFF..fmt，把后面的 fact/data 头都截掉（头总长 80 字节）。
      File(path).writeAsBytesSync(header.buffer.asUint8List(header.offsetInBytes, 60));
      await expectLater(repairWav(path), throwsFormatException);
    });

    test('非 WAV 文件抛 FormatException', () async {
      final String path = '${tempDir.path}/not-wav.wav';
      File(path).writeAsBytesSync(<int>[1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]);
      await expectLater(repairWav(path), throwsFormatException);
    });
  });

  group('readMonoFloat / readMonoWav', () {
    test('读取 PCM16：采样与采样率', () {
      final Float32List samples = patternSamples(1000);
      final String path = createWavFixture('${tempDir.path}/r1.wav', samples: samples);
      final Float32List out = readMonoFloat(path);
      expect(out.length, 1000);
      for (int i = 0; i < samples.length; i++) {
        expect(out[i], closeTo(samples[i], 1.5 / 32767));
      }
      final ({Float32List samples, int sampleRate}) info = readMonoWav(path);
      expect(info.sampleRate, 16000);
      expect(info.samples.length, 1000);
    });

    test('读取 float32：逐样本精确', () {
      final Float32List samples = patternSamples(513);
      final String path = createWavFixture(
        '${tempDir.path}/r2.wav',
        samples: samples,
        float32: true,
      );
      final Float32List out = readMonoFloat(path);
      expect(out.length, 513);
      for (int i = 0; i < samples.length; i++) {
        expect(out[i], samples[i]);
      }
    });

    test('读取立体声：取平均', () {
      final Float32List samples = Float32List.fromList(<double>[0.5, -1.0]);
      final String path = createWavFixture('${tempDir.path}/r3.wav', samples: samples, channels: 2);
      final Float32List out = readMonoFloat(path);
      expect(out.length, 2);
      expect(out[0], closeTo(0.5, 1.5 / 32767));
      expect(out[1], closeTo(-1.0, 1.5 / 32767));
    });

    test('读取 WavSegmentWriter 产物：样本数精确', () async {
      final WavSegmentWriter writer = WavSegmentWriter(tempDir.path);
      final String path = await writer.open('rec-r');
      await writer.write(patternSamples(4321));
      await writer.closeAndTruncate(2000);

      final Float32List out = readMonoFloat(path);
      expect(out.length, 2000);
    });
  });
}

/// 第一次 write 正常，之后模拟磁盘满（ENOSPC）的写盘器。
final class _DiskFullAfterOneWrite extends WavWriter {
  _DiskFullAfterOneWrite(RandomAccessFile file)
    : super(
        file,
        WavFormat(1, 16000, 2, 16, 16, FormatType.pcm16),
        StorageType.int16,
        extensible: false,
      );

  int _writes = 0;

  @override
  void write(IWavSamplesStorage chunk) {
    if (_writes++ > 0) {
      throw FileSystemException(
        '写入失败：磁盘已满',
        file.path,
        const OSError('No space left on device', 28),
      );
    }
    super.write(chunk);
  }
}
