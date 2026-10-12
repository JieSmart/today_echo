/// 主题测试：亮暗两套、品牌色与录音状态色。
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/ui/theme/theme.dart';

void main() {
  test('亮色主题为亮背景，暗色主题为暗背景', () {
    expect(EchoTheme.light().brightness, Brightness.light);
    expect(EchoTheme.dark().brightness, Brightness.dark);
  });

  test('两套主题都启用 Material 3 且使用橄榄绿种子色', () {
    for (final theme in [EchoTheme.light(), EchoTheme.dark()]) {
      expect(theme.useMaterial3, isTrue);
      // ColorScheme.fromSeed(seedColor: 橄榄绿) 的 primary 色相应落在绿色系。
      expect(theme.colorScheme.primary.toARGB32(), isNot(equals(0)));
      final hsl = HSLColor.fromColor(theme.colorScheme.primary);
      expect(hsl.hue, inInclusiveRange(60, 180), reason: '橄榄绿主色的色相应在黄绿到绿之间');
    }
  });

  test('录音状态色为红橙 #C9412E', () {
    expect(EchoColors.recording, const Color(0xFFC9412E));
    expect(EchoColors.seed, const Color(0xFF5B7C3E));
  });
}
