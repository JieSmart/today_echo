/// PseudoLiveTranscriber 的单元测试：用 fake 断句器与 fake 识别器验证行流时序
/// （段末才出定稿行、partial 恒空）、识别串行排队、reset 清空与在途结果丢弃、
/// dispose 释放。不依赖原生库。
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:echo_core/echo_core.dart';
import 'package:echo_speech/echo_speech.dart';
import 'package:flutter_test/flutter_test.dart';

/// 可编程断句器：push 只交付事先注入的段。
final class FakeSegmenter implements LiveSegmenter {
  final pending = <CompletedSpan>[];
  var resetCount = 0;
  var disposed = false;

  void emit(int startSample, int sampleCount) {
    pending.add(CompletedSpan(startSample: startSample, samples: Float32List(sampleCount)));
  }

  @override
  List<CompletedSpan> push(Float32List frame) {
    final spans = List.of(pending);
    pending.clear();
    return spans;
  }

  @override
  void reset() => resetCount++;

  @override
  void dispose() => disposed = true;
}

/// 可编程识别器：每次请求挂起一个 Completer，由测试按序完成。
final class FakeRecognizer implements SegmentRecognizer {
  final requests = <Float32List>[];
  final completers = <Completer<String>>[];
  var disposed = false;

  void complete(int index, String text) => completers[index].complete(text);

  @override
  Future<String> recognize(Float32List samples) {
    requests.add(samples);
    final completer = Completer<String>();
    completers.add(completer);
    return completer.future;
  }

  @override
  void dispose() => disposed = true;
}

PseudoLiveTranscriber build(FakeSegmenter segmenter, FakeRecognizer recognizer) =>
    PseudoLiveTranscriber(
      paths: const SpeechModelPaths('/m', ModelTier.max),
      recognizer: recognizer,
      segmenter: segmenter,
    );

void main() {
  test('段末才出定稿行：识别未回来时行流安静，回来后按段顺序追加', () async {
    final segmenter = FakeSegmenter();
    final recognizer = FakeRecognizer();
    final transcriber = build(segmenter, recognizer);
    final emissions = <List<LiveUtterance>>[];
    transcriber.lines.listen(emissions.add);

    transcriber.push(Float32List(512));
    await pumpEventQueue();
    expect(emissions, isEmpty, reason: '没有完成的语音段就没有任何行');

    segmenter.emit(0, 16000);
    transcriber.push(Float32List(512));
    await pumpEventQueue();
    expect(recognizer.requests, hasLength(1), reason: '段完成后立即送识别');
    expect(emissions, isEmpty, reason: '识别未完成不出行（段末才出字）');

    recognizer.complete(0, '你好世界。');
    await pumpEventQueue();
    expect(emissions, [
      [const LiveUtterance(speaker: 1, text: '你好世界。', start: Duration.zero)],
    ]);

    // 第二段：行按段顺序累加。
    segmenter.emit(32000, 16000);
    transcriber.push(Float32List(512));
    await pumpEventQueue();
    expect(recognizer.requests, hasLength(2));
    recognizer.complete(1, '第二句话。');
    await pumpEventQueue();
    expect(emissions.last.map((l) => l.text), ['你好世界。', '第二句话。']);
  });

  test('识别串行排队：上一段没回来前下一段不开始识别', () async {
    final segmenter = FakeSegmenter();
    final recognizer = FakeRecognizer();
    final transcriber = build(segmenter, recognizer);
    transcriber.lines.listen((_) {});

    segmenter.emit(0, 16000);
    transcriber.push(Float32List(512));
    await pumpEventQueue();
    expect(recognizer.requests, hasLength(1));

    // 第一段识别还没完成，再注入一段：不应并发识别。
    segmenter.emit(32000, 16000);
    transcriber.push(Float32List(512));
    await pumpEventQueue();
    expect(recognizer.requests, hasLength(1), reason: '排队串行，未轮到第二段');

    recognizer.complete(0, '第一句。');
    await pumpEventQueue();
    expect(recognizer.requests, hasLength(2), reason: '第一段收尾后才轮到第二段');
  });

  test('行 start 时间来自段起始采样（16 kHz），partial 恒为 false', () async {
    final segmenter = FakeSegmenter();
    final recognizer = FakeRecognizer();
    final transcriber = build(segmenter, recognizer);
    final emissions = <List<LiveUtterance>>[];
    transcriber.lines.listen(emissions.add);

    segmenter.emit(32000, 8000); // 2s 处开始的一段。
    transcriber.push(Float32List(512));
    await pumpEventQueue();
    recognizer.complete(0, '时间戳验证');
    await pumpEventQueue();

    final line = emissions.last.single;
    expect(line.start, const Duration(seconds: 2));
    expect(line.partial, isFalse, reason: '伪流式只有定稿行');
    expect(line.speaker, 1);
  });

  test('识别文本 trim 后为空不出行；识别器返回的文本只 trim 直接上屏', () async {
    final segmenter = FakeSegmenter();
    final recognizer = FakeRecognizer();
    final transcriber = build(segmenter, recognizer);
    final emissions = <List<LiveUtterance>>[];
    transcriber.lines.listen(emissions.add);

    segmenter.emit(0, 16000);
    transcriber.push(Float32List(512));
    await pumpEventQueue();
    recognizer.complete(0, '   ');
    await pumpEventQueue();
    expect(emissions, isEmpty, reason: '空文本不出行');

    segmenter.emit(32000, 16000);
    transcriber.push(Float32List(512));
    await pumpEventQueue();
    // 分档后处理（低档补标点、高档/max 繁转简）在识别 isolate 内完成
    // （SegmentRecognizer 契约），行流只负责 trim 与丢空行。
    recognizer.complete(1, ' 爲什麼 ');
    await pumpEventQueue();
    expect(emissions.last.single.text, '爲什麼');
  });

  test('reset 清空行并转发空表；旧片段在途识别结果按代数丢弃', () async {
    final segmenter = FakeSegmenter();
    final recognizer = FakeRecognizer();
    final transcriber = build(segmenter, recognizer);
    final emissions = <List<LiveUtterance>>[];
    transcriber.lines.listen(emissions.add);

    segmenter.emit(0, 16000);
    transcriber.push(Float32List(512));
    await pumpEventQueue();

    transcriber.reset(); // 旧片段尚在识别。
    expect(emissions.last, isEmpty);
    expect(segmenter.resetCount, 1);

    recognizer.complete(0, '旧片段的话');
    await pumpEventQueue();
    expect(emissions, hasLength(1), reason: '旧片段的识别结果被丢弃，不产生新行');

    // 新片段的段照常出字。
    segmenter.emit(0, 16000);
    transcriber.push(Float32List(512));
    await pumpEventQueue();
    expect(recognizer.requests, hasLength(2));
    recognizer.complete(1, '新片段');
    await pumpEventQueue();
    expect(emissions.last.map((l) => l.text), ['新片段']);
  });

  test('dispose 释放断句器与识别器，关闭行流，之后的 push 不再做事', () async {
    final segmenter = FakeSegmenter();
    final recognizer = FakeRecognizer();
    final transcriber = build(segmenter, recognizer);
    final closed = Completer<void>();
    transcriber.lines.listen((_) {}, onDone: closed.complete);

    segmenter.emit(0, 16000);
    transcriber.push(Float32List(512));
    await pumpEventQueue();
    expect(recognizer.requests, hasLength(1), reason: '先让一段识别进行中');

    transcriber.dispose();
    await closed.future;
    expect(segmenter.disposed, isTrue);
    expect(recognizer.disposed, isTrue);

    // 在途识别结果被静默丢弃：无崩溃、无输出。
    recognizer.complete(0, '不该出现');
    await pumpEventQueue();

    segmenter.emit(0, 16000);
    transcriber.push(Float32List(512));
    await pumpEventQueue();
    expect(recognizer.requests, hasLength(1), reason: 'dispose 后 push 不再送识别');
  });

  test('识别抛错只丢段，后续段照常出字', () async {
    final segmenter = FakeSegmenter();
    final recognizer = FakeRecognizer();
    final transcriber = build(segmenter, recognizer);
    final emissions = <List<LiveUtterance>>[];
    transcriber.lines.listen(emissions.add);

    segmenter.emit(0, 16000);
    transcriber.push(Float32List(512));
    await pumpEventQueue();
    recognizer.completers[0].completeError(StateError('模型加载失败'));
    await pumpEventQueue();
    expect(emissions, isEmpty, reason: '失败段被丢弃');

    segmenter.emit(32000, 16000);
    transcriber.push(Float32List(512));
    await pumpEventQueue();
    recognizer.complete(1, '下一句');
    await pumpEventQueue();
    expect(emissions.last.map((l) => l.text), ['下一句']);
  });
}
