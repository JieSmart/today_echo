/// 小端 PCM16 字节流到 Float32 采样的纯解码器。
///
/// 麦克风流（record 的 pcm16bits）以 Uint8List 事件推送，单个事件的字节数可能为
/// 奇数：本类把上一个事件遗留的「半个采样」字节与下一个事件的首字节拼接，
/// 保证采样不丢失不错位。解码为 [-1, 1] 的 float（除以 32768），与 wav_io 的
/// Int16 -> Float32 归一化一致。
library;

import 'dart:typed_data';

/// 有状态的小端 PCM16 解码器，跨事件保留残余字节。
final class Pcm16Decoder {
  int _pendingByte = -1;

  /// 是否存在跨事件遗留的字节（正常连续解码时一般为 false）。
  bool get hasPendingByte => _pendingByte >= 0;

  /// 解码一段小端 PCM16 字节，返回对应采样（[-1, 1]）。
  ///
  /// 若 [bytes] 总字节数（含上一事件遗留字节）为奇数，末尾单字节保留到
  /// 下一次调用拼接；尾部截断的半个采样不产出。
  Float32List decode(Uint8List bytes) {
    final bool hasPending = _pendingByte >= 0;
    final int totalBytes = bytes.length + (hasPending ? 1 : 0);
    final int sampleCount = totalBytes >> 1;
    final Float32List out = Float32List(sampleCount);

    int outIndex = 0;
    int byteIndex = 0;
    if (hasPending && sampleCount > 0) {
      out[outIndex++] = _pairToFloat(_pendingByte, bytes[0]);
      byteIndex = 1;
      _pendingByte = -1;
    }
    while (outIndex < sampleCount) {
      out[outIndex++] = _pairToFloat(bytes[byteIndex], bytes[byteIndex + 1]);
      byteIndex += 2;
    }
    if (byteIndex < bytes.length) {
      _pendingByte = bytes[byteIndex];
    }
    return out;
  }

  /// 丢弃遗留字节（切换录音源时使用）。
  void reset() => _pendingByte = -1;

  /// 小端两字节组装为有符号 16 位整数再归一化到 [-1, 1]。
  static double _pairToFloat(int low, int high) {
    final int unsigned = (high << 8) | low;
    // 16 位符号扩展（Dart int 是 64 位，不能靠移位截断）：0x8000 -> -32768。
    final int signed = unsigned < 0x8000 ? unsigned : unsigned - 0x10000;
    return signed / 32768.0;
  }
}
