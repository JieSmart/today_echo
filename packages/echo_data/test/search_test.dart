/// 检索输入构造的纯函数测试：FTS 短语引号转义与 LIKE 转义。
library;

import 'package:echo_data/echo_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ftsPhrase 加引号并翻倍内部引号', () {
    expect(ftsPhrase('你好'), '"你好"');
    expect(ftsPhrase('a"b'), '"a""b"');
    expect(ftsPhrase('*%_()'), '"*%_()"');
  });

  test('likePattern 转义 % _ 与反斜杠', () {
    expect(likePattern('abc'), '%abc%');
    expect(likePattern('50%'), r'%50\%%');
    expect(likePattern('a_b'), r'%a\_b%');
    expect(likePattern(r'a\b'), r'%a\\b%');
  });

  test('supportsTrigram 按码点计数', () {
    expect(supportsTrigram('ab'), isFalse);
    expect(supportsTrigram('abc'), isTrue);
    expect(supportsTrigram('火锅'), isFalse);
    expect(supportsTrigram('火锅店'), isTrue);
    expect(supportsTrigram('  abc '), isTrue); // trim 后判定
  });
}
