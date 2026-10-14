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

  test('两套主题都启用 Material 3 且主色系为琥珀（不是绿色、也不是旧靛紫）', () {
    for (final theme in [EchoTheme.light(), EchoTheme.dark()]) {
      expect(theme.useMaterial3, isTrue);
      final hsl = HSLColor.fromColor(theme.colorScheme.primary);
      // 琥珀：色相 30–50；明确排除绿色（60–180）与靛紫（220–280）。
      expect(hsl.hue, inInclusiveRange(30, 50), reason: '主色应落在琥珀区间');
    }
  });

  test('青瓷确认色是低饱和灰青（用户 2026-10-14 裁决：按原型保留）', () {
    final hsl = HSLColor.fromColor(EchoColors.jade);
    // 色相约 160（灰青）、饱和度低（< 0.3），不是鲜艳绿色。
    expect(hsl.saturation, lessThan(0.3), reason: '青瓷应为低饱和');
    expect(hsl.lightness, greaterThan(0.5), reason: '青瓷应足够亮（暗底上对比度 ≥ 7:1）');
  });

  test('录音/主动色与交互主色同为琥珀 #E2A75C，确认色为青瓷 #8FBBA9', () {
    expect(EchoColors.recording, const Color(0xFFE2A75C));
    expect(EchoColors.seed, const Color(0xFFE2A75C));
    expect(EchoColors.jade, const Color(0xFF8FBBA9));
  });

  test('暗色描边对齐原型 --line / --line-soft：卡片明显浮在夜底之上', () {
    // 结构断言：outlineVariant = --line-soft（卡片/发丝线）、outline = --line
    // （主描边），不再用 8% 透明度的旧 hairline（「黑上贴灰」）。
    expect(EchoColors.lineSoft, const Color(0xFF232933));
    expect(EchoColors.line, const Color(0xFF2B323E));
    expect(EchoTheme.dark().colorScheme.outlineVariant, EchoColors.lineSoft);
    expect(EchoTheme.dark().colorScheme.outline, EchoColors.line);
    // primary 显式指向琥珀一族，开关/滑块/选中态无紫残留。
    expect(EchoTheme.dark().colorScheme.primary, EchoColors.recording);
    expect(EchoTheme.light().colorScheme.primary, EchoColors.recordingInk);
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
