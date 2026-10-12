/// 转写结果的纯逻辑组装：把「VAD 片段 + 识别文本」换算成带相对时间戳的
/// [Utterance]，并过滤空文本。不依赖原生库，纯 Dart 可测。
library;

import 'package:echo_core/echo_core.dart' show Utterance;

/// 一个待组装的识别片段：VAD 给出的起始采样点、片段长度与识别文本。
final class RecognizedSpan {
  const RecognizedSpan({required this.startSample, required this.sampleCount, required this.text});

  final int startSample;
  final int sampleCount;
  final String text;
}

/// 按 16 kHz 把片段换算为 [Utterance]；文本 trim 后为空（未识别出内容）
/// 的片段被丢弃。结果按开始时间升序（输入顺序即 VAD 顺序）。
List<Utterance> buildUtterances(List<RecognizedSpan> spans, {int sampleRate = 16000}) {
  final utterances = <Utterance>[];
  for (final span in spans) {
    final text = span.text.trim();
    if (text.isEmpty || span.sampleCount <= 0) {
      continue;
    }
    utterances.add(
      Utterance(
        start: Duration(
          microseconds: span.startSample * Duration.microsecondsPerSecond ~/ sampleRate,
        ),
        end: Duration(
          microseconds:
              (span.startSample + span.sampleCount) * Duration.microsecondsPerSecond ~/ sampleRate,
        ),
        text: text,
      ),
    );
  }
  return utterances;
}
