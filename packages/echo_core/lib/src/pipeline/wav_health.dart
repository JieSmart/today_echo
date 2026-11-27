/// WAV 文件健康检查：供后处理流水线判断「降噪文件是否还可用」。
///
/// 动机（工单 jiedev/today_echo#1）：降噪文件一旦损坏（被清理工具截断、写盘
/// 中断、内容近静音），流水线与重转写都会复用它，反复产出同一坏结果——而
/// 原始音频可能是好的。这里用纯 Dart 读 WAV 头与样本幅度，给出可判定的
/// 健康结论，坏了就重新降噪或回退原始音频。
library;

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

/// 一次健康检查的结论。
final class WavHealth {
  const WavHealth({required this.exists, required this.durationSeconds, this.rms});

  /// 文件是否存在且能解析出 WAV 头。
  final bool exists;

  /// 音频时长（秒）；解析失败时为 0。
  final double durationSeconds;

  /// 整段 RMS（[-1, 1] float 口径）；无法解码样本（非 16-bit PCM）时为 null。
  final double? rms;

  /// 近静音：RMS 已知且低于判静阈值。
  bool get nearSilent {
    final value = rms;
    return value != null && value < silenceRms;
  }
}

/// 低于此 RMS（约 -80 dBFS）视为近静音——正常语音录音即使很轻也在 1e-3 量级
/// （实测真机最轻样本 RMS ≈ 473/32768 ≈ 0.014），降噪输出不该比这更静。
const double silenceRms = 1e-4;

/// 检查 [path] 的 WAV 健康状况；文件缺失、过小或头不合法都返回 exists=false。
///
/// 只支持标准 PCM WAV（fmt 块 + data 块）；样本位深非 16-bit 时仍给出时长，
/// 但不做 RMS 判静（本项目录音与降噪输出都是 16-bit，此分支只为不误伤）。
WavHealth checkWavHealth(String path) {
  final file = File(path);
  if (!file.existsSync()) {
    return const WavHealth(exists: false, durationSeconds: 0);
  }
  final bytes = file.readAsBytesSync();
  if (bytes.length < 44 || bytes.length % 2 != 0) {
    return const WavHealth(exists: false, durationSeconds: 0);
  }
  final view = ByteData.sublistView(bytes);
  if (
  // RIFF 头与 WAVE 标记。
  view.getUint32(0, Endian.little) != 0x46464952 ||
      view.getUint32(8, Endian.little) != 0x45564157) {
    return const WavHealth(exists: false, durationSeconds: 0);
  }
  // 逐块找 fmt 与 data（块前有 4 字节 id + 4 字节长度，Word 对齐）。
  var sampleRate = 0;
  var bitsPerSample = 0;
  var channels = 0;
  var dataOffset = -1;
  var dataLength = 0;
  var offset = 12;
  while (offset + 8 <= bytes.length) {
    final id = view.getUint32(offset, Endian.little);
    final size = view.getUint32(offset + 4, Endian.little);
    final body = offset + 8;
    if (id == 0x20746D66) {
      // 'fmt '
      channels = view.getUint16(body + 2, Endian.little);
      sampleRate = view.getUint32(body + 4, Endian.little);
      bitsPerSample = view.getUint16(body + 14, Endian.little);
    } else if (id == 0x61746164) {
      // 'data'
      dataOffset = body;
      dataLength = size;
      break;
    }
    offset = body + size + (size.isOdd ? 1 : 0);
  }
  if (dataOffset < 0 || sampleRate <= 0 || channels <= 0) {
    return const WavHealth(exists: false, durationSeconds: 0);
  }
  final frames =
      dataLength.clamp(0, bytes.length - dataOffset) ~/ (channels * (bitsPerSample ~/ 8));
  final durationSeconds = frames / sampleRate;
  if (bitsPerSample != 16) {
    return WavHealth(exists: true, durationSeconds: durationSeconds);
  }
  // 16-bit PCM：算整段 RMS（[-1, 1] 口径，与 sherpa readWave 一致）。
  final sampleCount = frames * channels;
  var sumSquares = 0.0;
  for (var i = 0; i < sampleCount; i++) {
    final v = view.getInt16(dataOffset + i * 2, Endian.little) / 32768.0;
    sumSquares += v * v;
  }
  final rms = sampleCount == 0 ? 0.0 : math.sqrt(sumSquares / sampleCount);
  return WavHealth(exists: true, durationSeconds: durationSeconds, rms: rms);
}
