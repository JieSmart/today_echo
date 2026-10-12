/// buildUtterances 的纯逻辑测试：时间换算、trim、空文本丢弃。
library;

import 'package:echo_speech/echo_speech.dart';
import 'package:flutter_test/flutter_test.dart';

RecognizedSpan span(int startSample, int sampleCount, String text) =>
    RecognizedSpan(startSample: startSample, sampleCount: sampleCount, text: text);

void main() {
  test('按 16 kHz 换算 start/end（相对文件开头）', () {
    final utterances = buildUtterances([span(16000, 32000, '第一句'), span(64000, 8000, '第二句')]);
    expect(utterances, hasLength(2));
    expect(utterances[0].start, const Duration(seconds: 1));
    expect(utterances[0].end, const Duration(seconds: 3));
    expect(utterances[1].start, const Duration(seconds: 4));
    expect(utterances[1].end, const Duration(milliseconds: 4500));
    expect(utterances[1].text, '第二句');
  });

  test('时间换算取整到毫秒（sampleRate 整除）', () {
    // 0.1 s = 1600 采样。
    final utterances = buildUtterances([span(1600, 1600, 'a')]);
    expect(utterances.single.start, const Duration(milliseconds: 100));
    expect(utterances.single.end, const Duration(milliseconds: 200));
  });

  test('空文本与纯空白文本被丢弃', () {
    final utterances = buildUtterances([
      span(0, 16000, ''),
      span(16000, 16000, '   '),
      span(32000, 16000, '有内容'),
    ]);
    expect(utterances, hasLength(1));
    expect(utterances.single.text, '有内容');
    expect(utterances.single.start, const Duration(seconds: 2));
  });

  test('文本首尾空白被 trim', () {
    final utterances = buildUtterances([span(0, 16000, '  你好  ')]);
    expect(utterances.single.text, '你好');
  });

  test('零长度片段被丢弃', () {
    expect(buildUtterances([span(0, 0, 'x')]), isEmpty);
  });

  test('自定义采样率换算', () {
    final utterances = buildUtterances([span(8000, 8000, 'x')], sampleRate: 8000);
    expect(utterances.single.start, const Duration(seconds: 1));
    expect(utterances.single.end, const Duration(seconds: 2));
  });
}
