/// 主题测试：亮暗两套、两套主色调变体、品牌色与录音状态色、去绿无渐变的承诺。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/ui/theme/theme.dart';

void main() {
  test('亮色主题为暖纸灰底，暗色主题为深夜蓝黑底', () {
    expect(EchoTheme.light().brightness, Brightness.light);
    expect(EchoTheme.dark().brightness, Brightness.dark);
    expect(EchoTheme.light().scaffoldBackgroundColor, EchoColors.paper);
    expect(EchoTheme.dark().scaffoldBackgroundColor, EchoColors.night);
  });

  test('默认变体两套主题都启用 Material 3 且主色系为琥珀（不是绿色、也不是旧靛紫）', () {
    for (final theme in [EchoTheme.light(), EchoTheme.dark()]) {
      expect(theme.useMaterial3, isTrue);
      final hsl = HSLColor.fromColor(theme.colorScheme.primary);
      // 琥珀：色相 30–50；明确排除绿色（60–180）与靛紫（220–280）。
      expect(hsl.hue, inInclusiveRange(30, 50), reason: '主色应落在琥珀区间');
    }
  });

  test('月浸靛青变体：主色换成月色靛青 #8FAEDC，结构色走月色冷调', () {
    // 暗色用原型 accent 本色；亮色用 Ink 档保对比度。
    expect(
      EchoTheme.dark(variant: AppThemeVariant.moon).colorScheme.primary,
      EchoColors.moonAccent,
    );
    expect(
      EchoTheme.light(variant: AppThemeVariant.moon).colorScheme.primary,
      EchoColors.moonAccentInk,
    );
    expect(
      EchoTheme.dark(variant: AppThemeVariant.moon).scaffoldBackgroundColor,
      EchoColors.moonNight,
    );
    expect(
      EchoTheme.light(variant: AppThemeVariant.moon).scaffoldBackgroundColor,
      EchoColors.moonPaper,
    );

    // 月色靛青是蓝紫调（色相 200–240）——这是用户要的第二套主题，
    // 与「不要旧靛紫做交互态」的灯下誊写默认不冲突。
    final hsl = HSLColor.fromColor(EchoColors.moonAccent);
    expect(hsl.hue, inInclusiveRange(200, 240), reason: '月色靛青应落在蓝紫区间');
  });

  test('两套变体都注册 EchoPalette 扩展，accent 随变体切换、青瓷不变', () {
    final lampDark = EchoTheme.dark().extension<EchoPalette>()!;
    final moonDark = EchoTheme.dark(variant: AppThemeVariant.moon).extension<EchoPalette>()!;
    expect(lampDark.variant, AppThemeVariant.lamp);
    expect(moonDark.variant, AppThemeVariant.moon);
    expect(lampDark.accent, EchoColors.recording);
    expect(moonDark.accent, EchoColors.moonAccent);
    // 状态色（青瓷/青灰/红）不随变体走。
    expect(EchoColors.jade, const Color(0xFF8FBBA9));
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

  test('accentOnSurface：暗色用本色、亮色用 Ink 档（两套变体都如此）', () {
    for (final variant in AppThemeVariant.values) {
      final dark = EchoTheme.dark(variant: variant).extension<EchoPalette>()!;
      final light = EchoTheme.light(variant: variant).extension<EchoPalette>()!;
      expect(dark.accentOnSurface, dark.accent);
      expect(light.accentOnSurface, light.accentInk);
    }
  });
}
