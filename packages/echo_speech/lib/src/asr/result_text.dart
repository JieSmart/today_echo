/// 离线识别结果的容错读取：sherpa-onnx 的 `getResult` 在文本含控制字符时解析失败。
///
/// LLM 系识别模型（高档 Qwen3-ASR）偶尔会在输出里带换行等控制字符，native 侧
/// 拼 JSON 时没有转义，Dart 的 `jsonDecode` 会抛 `FormatException`（实测一天里
/// 两个片段因此整段转写失败、丢掉了同一片段其余全部句子）。这里在解析失败时
/// 取出异常里携带的原始 JSON，把字符串字面量内的裸控制字符转义后重新解析，
/// 尽量保住识别文本。
library;

import 'dart:convert';

/// 把 JSON 文本里字符串字面量内部的裸控制字符转义，使其可被 `jsonDecode` 接受。
///
/// 只处理 `< 0x20` 的控制字符（换行、制表、回车等）与已转义序列的正确跳过；
/// 字符串字面量之外的内容原样保留（那里本就不允许裸控制字符，但保留原样
/// 能让下一次解析给出准确报错）。
String escapeControlCharsInJsonSource(String source) {
  final out = StringBuffer();
  var inString = false;
  var escaped = false;
  for (final rune in source.runes) {
    if (!inString) {
      if (rune == 0x22) inString = true;
      out.writeCharCode(rune);
      continue;
    }
    if (escaped) {
      escaped = false;
      out.writeCharCode(rune);
      continue;
    }
    if (rune == 0x5C) {
      escaped = true;
      out.writeCharCode(rune);
      continue;
    }
    if (rune == 0x22) {
      inString = false;
      out.writeCharCode(rune);
      continue;
    }
    if (rune < 0x20) {
      switch (rune) {
        case 0x0A:
          out.write(r'\n');
        case 0x0D:
          out.write(r'\r');
        case 0x09:
          out.write(r'\t');
        case 0x08:
          out.write(r'\b');
        case 0x0C:
          out.write(r'\f');
        default:
          out.write('\\u${rune.toRadixString(16).padLeft(4, '0')}');
      }
      continue;
    }
    out.writeCharCode(rune);
  }
  return out.toString();
}

/// 尽力从 [error] 的原始 JSON 里取出 `text` 字段；取不到时返回 null。
///
/// [error] 必须来自 `jsonDecode`（`FormatException.source` 为原始字符串）。
String? textFromMalformedResult(FormatException error) {
  final source = error.source;
  if (source is! String) return null;
  try {
    final decoded = jsonDecode(escapeControlCharsInJsonSource(source));
    if (decoded is Map) {
      final text = decoded['text'];
      if (text is String) return text;
    }
  } on FormatException {
    return null;
  }
  return null;
}
