"""从 OpenCC（Apache-2.0）的 TSCharacters/TSPhrases 字典生成 Dart 繁转简表。

用法：python3 tool/gen_t2s.py tool/TSCharacters.txt tool/TSPhrases.txt > lib/src/asr/t2s_table.g.dart
字典来源：https://github.com/BYVoid/OpenCC/tree/master/data/dictionary
"""
import sys

def load(path):
    d = {}
    for line in open(path, encoding='utf-8'):
        if line.startswith('#') or not line.strip():
            continue
        k, v = line.rstrip('\n').split('\t')
        d[k] = v.split(' ')[0]
    return d

chars, phrases = load(sys.argv[1]), load(sys.argv[2])
src = ''.join(chars.keys())
dst = ''.join(chars[k] for k in chars)
assert len(src) == len(dst)
esc = lambda s: s.replace('\\', '\\\\').replace("'", "\\'").replace('$', '\\$')
out = ['// 由 tool/gen_t2s.py 从 OpenCC 字典生成（Apache-2.0，© BYVoid），请勿手改。',
       '// ignore_for_file: lines_longer_than_80_chars', '',
       "part of 'traditional_to_simplified.dart';", '',
       "const String _tChars = '" + esc(src) + "';",
       "const String _sChars = '" + esc(dst) + "';", '',
       'const Map<String, String> _phrases = {']
for k, v in phrases.items():
    out.append("  '" + esc(k) + "': '" + esc(v) + "',")
out.append('};')
print('\n'.join(out))
