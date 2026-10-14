/// 主题测试：亮暗两套、品牌色与录音状态色、去绿无渐变的承诺。
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/ui/models/aurora.dart';
import 'package:today_echo/ui/theme/theme.dart';

void main() {
  test('亮色主题为暖纸灰底，暗色主题为深夜蓝黑底', () {
    expect(EchoTheme.light().brightness, Brightness.light);
    expect(EchoTheme.dark().brightness, Brightness.dark);
    expect(EchoTheme.light().scaffoldBackgroundColor, EchoColors.paper);
    expect(EchoTheme.dark().scaffoldBackgroundColor, EchoColors.night);
  });

  test('两套主题都启用 Material 3 且主色系为靛紫（不是绿色）', () {
    for (final theme in [EchoTheme.light(), EchoTheme.dark()]) {
      expect(theme.useMaterial3, isTrue);
      final hsl = HSLColor.fromColor(theme.colorScheme.primary);
      // 靛紫：色相 220–280；明确排除绿色（60–180）。
      expect(hsl.hue, inInclusiveRange(220, 280), reason: '主色应落在靛紫区间');
    }
  });

  test('青瓷确认色是低饱和灰青（用户 2026-10-14 裁决：按原型保留）', () {
    final hsl = HSLColor.fromColor(EchoColors.jade);
    // 色相约 160（灰青）、饱和度低（< 0.3），不是鲜艳绿色。
    expect(hsl.saturation, lessThan(0.3), reason: '青瓷应为低饱和');
    expect(hsl.lightness, greaterThan(0.5), reason: '青瓷应足够亮（暗底上对比度 ≥ 7:1）');
  });

  test('录音/主动色为琥珀 #E2A75C，交互主色为靛紫 #5B5BD6，确认色为青瓷 #8FBBA9', () {
    expect(EchoColors.recording, const Color(0xFFE2A75C));
    expect(EchoColors.seed, const Color(0xFF5B5BD6));
    expect(EchoColors.jade, const Color(0xFF8FBBA9));
  });

  test('模型页光环为单一强调色，极光配色里没有绿色', () {
    expect(Aurora.ring, Aurora.violet);
    // 夜色底上没有绿色系颜色：已知的全部颜色都不落在绿色色相段。
    for (final color in [
      Aurora.night,
      Aurora.violetGlow,
      Aurora.tealGlow,
      Aurora.violet,
      Aurora.cyan,
      Aurora.ink,
      Aurora.muted,
      Aurora.faint,
      Aurora.warn,
      Aurora.danger,
      Aurora.ring,
    ]) {
      final hsl = HSLColor.fromColor(color);
      final isGreen = hsl.hue >= 70 && hsl.hue <= 170 && hsl.saturation > 0.2;
      expect(isGreen, isFalse, reason: '颜色 ${color.toARGB32()} 不应是绿色');
    }
  });
}
