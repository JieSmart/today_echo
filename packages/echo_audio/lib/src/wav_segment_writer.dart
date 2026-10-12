/// 录音片段写盘器：边录边写 WAV（PCM16 / 16 kHz / 单声道），支持尾部截断。
///
/// - 文件布局：`<root>/raw/YYYY-MM-DD/<recordingId>.wav`，目录自动创建；
///   日期取自可注入的时钟（测试可固定）。
/// - 基于 wav_io 的 `WavWriter`（RandomAccessFile 边写边落盘，崩溃时至少
///   已写数据在盘上）。
/// - [WavSegmentWriter.closeAndTruncate] 只保留前 keepSamples 个采样：
///   先正常收尾，再流式复制「新头 + 前 keepSamples 帧数据」到临时文件后
///   原子替换，保证产物头与数据一致。
/// - [repairWav] 修复异常退出遗留的文件：按实际文件长度回填 RIFF/data
///   大小字段，启动时可对遗留文件批量调用。
library;

import 'dart:io';
import 'dart:typed_data';

// 临时措施：直接引用契约文件而非 echo_core 的伞形导出——当前分支上 echo_core
// 的领域模型（models/）仍在并行开发，伞形导出暂时不可编译；契约本身是稳定
// 的。等 echo_core 模型合入后应改回伞形导出（详见汇报）。
// ignore: implementation_imports
import 'package:echo_core/src/contracts/audio.dart';
import 'package:wav_io/wav_io.dart';
import 'package:wav_io/wav_writer.dart';

/// 本包统一的录音参数：16 kHz 单声道 PCM16。
const int kEchoSampleRate = 16000;

WavFormat _echoWavFormat() {
  return WavFormat(
    1,
    kEchoSampleRate,
    2, // blockAlign：单声道 16 位 = 2 字节
    16,
    16,
    FormatType.pcm16,
    channelMask: SPEAKER_FRONT_CENTER,
  );
}

/// 在文件上逐块扫描，定位 data 块数据的起始偏移（无需整文件载入内存）。
int _findDataChunkOffsetInFile(RandomAccessFile file) {
  final int fileLength = file.lengthSync();
  if (fileLength < 12) {
    throw const FormatException('不是 RIFF/WAVE 文件');
  }
  file.setPositionSync(0);
  final Uint8List riff = file.readSync(12);
  final ByteData riffView = ByteData.sublistView(riff);
  final int magic = riffView.getUint32(0, Endian.big);
  if (magic != RIFF_ID || riffView.getUint32(8, Endian.big) != WAVE_ID) {
    throw const FormatException('不是 RIFF/WAVE 文件');
  }
  int pos = 12;
  while (pos + 8 <= fileLength) {
    file.setPositionSync(pos);
    final ByteData chunkHeader = ByteData.sublistView(file.readSync(8));
    final int id = chunkHeader.getUint32(0, Endian.big);
    final int size = chunkHeader.getUint32(4, Endian.little);
    if (id == data_ID) {
      return pos + 8;
    }
    pos += 8 + size + (size & 1); // RIFF 块按 2 字节对齐
  }
  throw const FormatException('未找到 data 块');
}

/// 把 float 采样量化为 Int16（满幅 [-1, 1] 映射到 [-32768, 32767]）。
Int16Storage floatToInt16Storage(Float32List samples) {
  final Int16Storage storage = Int16Storage(samples.length, 1);
  final Int16List data = storage.samplesData[0];
  for (int i = 0; i < samples.length; i++) {
    int v = (samples[i] * 32767.0).round();
    if (v > 32767) {
      v = 32767;
    } else if (v < -32768) {
      v = -32768;
    }
    data[i] = v;
  }
  return storage;
}

/// 定位 WAV 文件中 data 块数据的起始偏移（跳过 RIFF/fmt/fact 等前置块）。
int findDataChunkOffset(Uint8List bytes) {
  if (bytes.length < 12 ||
      bytes[0] != 0x52 ||
      bytes[1] != 0x49 ||
      bytes[2] != 0x46 ||
      bytes[3] != 0x46 ||
      bytes[8] != 0x57 ||
      bytes[9] != 0x41 ||
      bytes[10] != 0x56 ||
      bytes[11] != 0x45) {
    throw const FormatException('不是 RIFF/WAVE 文件');
  }
  final ByteData view = ByteData.sublistView(bytes);
  int pos = 12;
  while (pos + 8 <= bytes.length) {
    final String id = String.fromCharCodes(bytes.sublist(pos, pos + 4));
    final int size = view.getUint32(pos + 4, Endian.little);
    if (id == 'data') {
      return pos + 8;
    }
    pos += 8 + size + (size & 1); // RIFF 块按 2 字节对齐
  }
  throw const FormatException('未找到 data 块');
}

/// 修复异常退出遗留的 WAV 文件：按文件实际长度回填 RIFF 与 data 大小。
///
/// 前提是 RIFF/WAVE 魔数与 data 块头完整（WavWriter 打开文件时即写入完整
/// 头，崩溃遗留的文件满足该前提）；否则抛出 [FormatException]。
Future<void> repairWav(String path) async {
  final File file = File(path);
  final Uint8List bytes = await file.readAsBytes();
  final int dataOffset = findDataChunkOffset(bytes);
  final int dataSize = (bytes.length - dataOffset) & ~0x1; // 按 2 字节对齐
  final ByteData view = ByteData.sublistView(bytes);
  view.setUint32(dataOffset - 4, dataSize, Endian.little);
  view.setUint32(4, bytes.length - 8, Endian.little);
  await file.writeAsBytes(bytes, flush: true);
}

/// [SegmentWriter] 的 WAV 文件实现。
final class WavSegmentWriter implements SegmentWriter {
  /// [rootDir] 为录音根目录；[now] 可注入时钟（测试固定日期目录）。
  WavSegmentWriter(this.rootDir, {DateTime Function()? now}) : _now = now ?? DateTime.now;

  final String rootDir;
  final DateTime Function() _now;

  WavWriter? _writer;
  String? _path;
  int _writtenSamples = 0;

  /// 当前已写入的采样数。
  int get writtenSamples => _writtenSamples;

  @override
  Future<String> open(String recordingId) async {
    if (_writer != null) {
      throw StateError('WavSegmentWriter 已打开文件：$_path，须先 closeAndTruncate');
    }
    final DateTime date = _now();
    final String dateDir =
        '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
    final Directory dir = Directory('$rootDir/raw/$dateDir');
    await dir.create(recursive: true);
    final String path = '${dir.path}/$recordingId.wav';
    final RandomAccessFile file = File(path).openSync(mode: FileMode.write);
    _writer = WavWriter(file, _echoWavFormat(), StorageType.int16);
    _path = path;
    _writtenSamples = 0;
    return path;
  }

  @override
  Future<void> write(Float32List samples) async {
    final WavWriter? writer = _writer;
    if (writer == null) {
      throw StateError('WavSegmentWriter 未打开文件，须先 open');
    }
    if (samples.isEmpty) {
      return;
    }
    writer.write(floatToInt16Storage(samples));
    _writtenSamples += samples.length;
  }

  @override
  Future<void> closeAndTruncate(int keepSamples) async {
    final WavWriter? writer = _writer;
    if (writer == null) {
      throw StateError('WavSegmentWriter 未打开文件，须先 open');
    }
    int keep = keepSamples;
    if (keep < 0) {
      keep = 0;
    } else if (keep > _writtenSamples) {
      keep = _writtenSamples;
    }
    _writer = null;
    writer.close(); // 回写完整头并关闭文件。
    if (keep < _writtenSamples) {
      await _rewriteTruncated(keep);
    }
  }

  /// 用「新头 + 前 [keep] 帧数据」重写文件：流式复制到临时文件后原子替换，
  /// 中途失败时原文件仍在，不会出现不可读的半成品。
  Future<void> _rewriteTruncated(int keep) async {
    final String path = _path!;
    final RandomAccessFile src = File(path).openSync();
    final String tmpPath = '$path.tmp';
    final RandomAccessFile dst = File(tmpPath).openSync(mode: FileMode.write);
    try {
      final ByteData header = writeWavHeader(_echoWavFormat(), StorageType.int16, keep);
      dst.writeFromSync(header.buffer.asUint8List(header.offsetInBytes, header.lengthInBytes));
      final int dataOffset = _findDataChunkOffsetInFile(src);
      src.setPositionSync(dataOffset);
      int remaining = keep * 2;
      while (remaining > 0) {
        final Uint8List chunk = src.readSync(remaining < 1 << 20 ? remaining : 1 << 20);
        if (chunk.isEmpty) {
          break;
        }
        dst.writeFromSync(chunk);
        remaining -= chunk.length;
      }
    } finally {
      src.closeSync();
      dst.closeSync();
    }
    File(tmpPath).renameSync(path);
  }
}
