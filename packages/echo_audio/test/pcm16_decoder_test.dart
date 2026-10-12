/// Pcm16Decoder 的单元测试：正负满幅、零值、奇数字节跨事件拼接、空事件。
library;

import 'dart:typed_data';

import 'package:echo_audio/echo_audio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Pcm16Decoder', () {
    test('解码正负满幅与零', () {
      final Pcm16Decoder decoder = Pcm16Decoder();
      final Float32List out = decoder.decode(
        Uint8List.fromList(<int>[0x00, 0x80, 0x00, 0x00, 0xFF, 0x7F]),
      );
      expect(out.length, 3);
      expect(out[0], -1.0); // 0x8000 -> -32768 -> -1.0
      expect(out[1], 0.0);
      expect(out[2], closeTo(32767 / 32768, 1e-12));
    });

    test('奇数字节跨事件拼接：残余字节与下一事件首字节拼成一个采样', () {
      final Pcm16Decoder decoder = Pcm16Decoder();
      // 事件 1：3 字节 = 1 个完整采样 (0x0001) + 残余低字节 0x02。
      final Float32List first = decoder.decode(Uint8List.fromList(<int>[0x01, 0x00, 0x02]));
      expect(first.length, 1);
      expect(first[0], closeTo(1 / 32768, 1e-12));
      expect(decoder.hasPendingByte, isTrue);

      // 事件 2：首字节 0x03 与残余 0x02 拼成 0x0302，再一个完整采样 (0xFFFF)。
      final Float32List second = decoder.decode(Uint8List.fromList(<int>[0x03, 0xFF, 0xFF]));
      expect(second.length, 2);
      expect(second[0], closeTo(0x0302 / 32768, 1e-12));
      expect(second[1], closeTo(-1.0 / 32768, 1e-12));
      expect(decoder.hasPendingByte, isFalse);
    });

    test('事件恰好结束在采样边界时无残余', () {
      final Pcm16Decoder decoder = Pcm16Decoder();
      decoder.decode(Uint8List.fromList(<int>[0x01, 0x00, 0x02, 0x00]));
      expect(decoder.hasPendingByte, isFalse);
    });

    test('空事件：无输出且保留残余字节', () {
      final Pcm16Decoder decoder = Pcm16Decoder();
      decoder.decode(Uint8List.fromList(<int>[0x0A]));
      expect(decoder.hasPendingByte, isTrue);

      final Float32List out = decoder.decode(Uint8List(0));
      expect(out, isEmpty);
      expect(decoder.hasPendingByte, isTrue);

      final Float32List completed = decoder.decode(Uint8List.fromList(<int>[0x00]));
      expect(completed.length, 1);
      expect(completed[0], 0x000A / 32768);
      expect(decoder.hasPendingByte, isFalse);
    });

    test('reset 丢弃残余字节', () {
      final Pcm16Decoder decoder = Pcm16Decoder();
      decoder.decode(Uint8List.fromList(<int>[0x0A]));
      decoder.reset();
      expect(decoder.hasPendingByte, isFalse);
      final Float32List out = decoder.decode(Uint8List.fromList(<int>[0x01, 0x00]));
      expect(out[0], closeTo(1 / 32768, 1e-12));
    });

    test('按任意奇偶长度切块解码与整体解码结果一致', () {
      // 构造 1000 个伪随机采样的小端字节。
      final Uint8List bytes = Uint8List(2000);
      int seed = 42;
      for (int i = 0; i < bytes.length; i++) {
        seed = (seed * 1103515245 + 12345) & 0x7FFFFFFF;
        bytes[i] = seed & 0xFF;
      }
      final Pcm16Decoder chunked = Pcm16Decoder();
      final List<double> collected = <double>[];
      int offset = 0;
      int step = 3;
      while (offset < bytes.length) {
        final int end = (offset + step).clamp(0, bytes.length);
        collected.addAll(chunked.decode(bytes.sublist(offset, end)));
        offset = end;
        step = step == 3 ? 17 : 3;
      }
      expect(chunked.hasPendingByte, isFalse);
      expect(collected.length, 1000);
      final Float32List reference = Pcm16Decoder().decode(bytes);
      for (int i = 0; i < reference.length; i++) {
        expect(collected[i], reference[i]);
      }
    });
  });
}
