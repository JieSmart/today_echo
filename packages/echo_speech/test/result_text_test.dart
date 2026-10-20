/// 识别结果容错解析的测试：裸控制字符转义、正常 JSON 不受影响、取不到时返回 null。
library;

import 'dart:convert';

import 'package:echo_speech/echo_speech.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('escapeControlCharsInJsonSource', () {
    test('字符串内的换行/制表/回车被转义后可解析', () {
      const source = '{"text": "第一行\n第二行\t带制表\r回车"}';
      final fixed = escapeControlCharsInJsonSource(source);
      final decoded = jsonDecode(fixed) as Map<String, Object?>;
      expect(decoded['text'], '第一行\n第二行\t带制表\r回车');
    });

    test('其它控制字符转成 \\u00XX', () {
      final source = '{"text": "a\u0001b"}';
      final decoded = jsonDecode(escapeControlCharsInJsonSource(source)) as Map<String, Object?>;
      expect(decoded['text'], 'a\u0001b');
    });

    test('已有的合法转义不被重复转义', () {
      const source = r'{"text": "换行是\n转义，引号是\"，反斜杠是\\"}';
      final decoded = jsonDecode(escapeControlCharsInJsonSource(source)) as Map<String, Object?>;
      expect(decoded['text'], '换行是\n转义，引号是"，反斜杠是\\');
    });

    test('字符串外的内容原样保留（含中文与数组）', () {
      const source = '{"text": "你好", "tokens": ["你", "好"], "lang": "zh"}';
      expect(escapeControlCharsInJsonSource(source), source);
    });

    test('合法 JSON 经处理后仍等价', () {
      const source = '{"text": "无控制字符", "tokens": []}';
      expect(jsonDecode(escapeControlCharsInJsonSource(source)), jsonDecode(source));
    });
  });

  group('textFromMalformedResult', () {
    test('从格式错误的原始 JSON 中取出 text（真实故障样本形状）', () {
      const raw = '{"lang": "", "emotion": "", "event": "", "text": "提纲\n继续"}';
      FormatException? caught;
      try {
        jsonDecode(raw);
      } on FormatException catch (e) {
        caught = e;
      }
      expect(caught, isNotNull);
      expect(textFromMalformedResult(caught!), '提纲\n继续');
    });

    test('原始字符串不是 JSON 时返回 null', () {
      FormatException? caught;
      try {
        jsonDecode('not json at all');
      } on FormatException catch (e) {
        caught = e;
      }
      expect(textFromMalformedResult(caught!), isNull);
    });

    test('缺 text 字段时返回 null', () {
      FormatException? caught;
      try {
        jsonDecode('{"lang": "zh", "text": "ok\nextra"}');
      } on FormatException catch (e) {
        caught = e;
      }
      expect(caught, isNotNull);
      expect(textFromMalformedResult(caught!), 'ok\nextra');

      final notText = FormatException('x', '{"lang": "zh"}');
      expect(textFromMalformedResult(notText), isNull);
    });

    test('异常没有携带原始字符串时返回 null', () {
      expect(textFromMalformedResult(const FormatException('boom')), isNull);
    });
  });
}
