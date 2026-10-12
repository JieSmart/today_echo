/// splitChunks 分块边界计算的测试。
library;

import 'package:echo_speech/echo_speech.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('整除时块数与边界正确', () {
    final chunks = splitChunks(480000, 480000); // 30 s @16 kHz
    expect(chunks, hasLength(1));
    expect(chunks.single.startSample, 0);
    expect(chunks.single.endSample, 480000);
    expect(chunks.single.length, 480000);
  });

  test('有余数时尾块更短', () {
    final chunks = splitChunks(500000, 480000);
    expect(chunks, hasLength(2));
    expect(chunks[0].startSample, 0);
    expect(chunks[0].endSample, 480000);
    expect(chunks[1].startSample, 480000);
    expect(chunks[1].endSample, 500000);
    expect(chunks[1].length, 20000);
  });

  test('多块首尾相接、无缝覆盖', () {
    const total = 16000 * 60 * 10; // 10 分钟
    final chunks = splitChunks(total, 16000 * 30);
    for (var i = 0; i < chunks.length; i++) {
      expect(chunks[i].startSample, i * 16000 * 30);
      if (i + 1 < chunks.length) {
        expect(chunks[i].endSample, chunks[i + 1].startSample);
      }
    }
    expect(chunks.last.endSample, total);
    expect(chunks, hasLength(20));
  });

  test('空输入返回空列表', () {
    expect(splitChunks(0, 1000), isEmpty);
  });

  test('非法块长抛出 RangeError', () {
    expect(() => splitChunks(1000, 0), throwsRangeError);
    expect(() => splitChunks(1000, -1), throwsRangeError);
  });
}
