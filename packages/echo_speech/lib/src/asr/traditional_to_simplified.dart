/// 繁体转简体：高档的 Qwen3-ASR 有时会输出繁体字，转写结果统一转成简体。
///
/// 字表来自 OpenCC（Apache-2.0）的 TSCharacters 与 TSPhrases，先按最长词组匹配，
/// 再逐字替换。只做「繁 → 简」单向转换，不处理地区用词差异。
library;

part 't2s_table.g.dart';

final Map<int, String> _charMap = () {
  final t = _tChars.runes.toList();
  final s = _sChars.runes.toList();
  return {for (var i = 0; i < t.length; i++) t[i]: String.fromCharCode(s[i])};
}();

final int _maxPhraseRunes = _phrases.keys.fold(
  0,
  (m, k) => k.runes.length > m ? k.runes.length : m,
);

/// 把 [text] 中的繁体字转换为简体；非汉字原样保留。
String toSimplified(String text) {
  final runes = text.runes.toList();
  final out = StringBuffer();
  var i = 0;
  while (i < runes.length) {
    var matched = false;
    final maxLen = (runes.length - i).clamp(0, _maxPhraseRunes);
    for (var len = maxLen; len >= 2; len--) {
      final candidate = String.fromCharCodes(runes, i, i + len);
      final replacement = _phrases[candidate];
      if (replacement != null) {
        out.write(replacement);
        i += len;
        matched = true;
        break;
      }
    }
    if (matched) continue;
    final r = runes[i];
    out.write(_charMap[r] ?? String.fromCharCode(r));
    i++;
  }
  return out.toString();
}
