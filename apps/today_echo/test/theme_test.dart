/// 主题测试（环 3a + 环 13 清零）：Prism 主题（琥珀 seed、tinted、暖纸/夜墨底）
/// 与语义色 token 的迁入（UI.md §3 迁移表、拍板 3）。混排期 Material 主题桥
/// 已删（环 13），不再有 EchoPalette/EchoTheme/buildMaterialBridgeTheme。
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import 'package:today_echo/ui/theme/theme.dart';

void main() {
  test('Prism 主题：亮色暖纸底 / 暗色夜墨底，brightness 正确', () {
    final light = EchoPrismTheme.light();
    final dark = EchoPrismTheme.dark();
    expect(light.colorScheme.brightness, Brightness.light);
    expect(dark.colorScheme.brightness, Brightness.dark);
    expect(light.scaffoldBackgroundColor, EchoColors.paper);
    expect(dark.scaffoldBackgroundColor, EchoColors.night);
  });

  test('琥珀 seed：两套主题主色都落在琥珀区间（不是绿色、也不是旧靛紫）', () {
    for (final theme in [EchoPrismTheme.light(), EchoPrismTheme.dark()]) {
      final hsl = HSLColor.fromColor(theme.colorScheme.primary);
      // 琥珀：色相 30–50；明确排除绿色（60–180）与靛紫/月色蓝（200–280）。
      expect(hsl.hue, inInclusiveRange(30, 50), reason: '主色应落在琥珀区间');
    }
  });

  test('ColorStyle.tinted：与 tinted 种子方案一致、与默认 soft 不同', () {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      final theme = brightness == Brightness.light ? EchoPrismTheme.light() : EchoPrismTheme.dark();
      final tinted = prism.seededColorScheme(
        seedColor: EchoColors.seed,
        brightness: brightness,
        style: prism.ColorStyle.tinted,
      );
      final soft = prism.seededColorScheme(
        seedColor: EchoColors.seed,
        brightness: brightness,
        style: prism.ColorStyle.soft,
      );
      expect(theme.colorScheme.primary, tinted.primary, reason: '主题应走 tinted 取色通道');
      expect(theme.colorScheme.primary, isNot(soft.primary), reason: '不是 fromSeed 默认 soft');
    }
  });

  test('迁入项 token 保留定义（UI.md §3.1）：青瓷/青灰/危险/纸墨底/说话人五色', () {
    expect(EchoColors.seed, const Color(0xFFE2A75C));
    expect(EchoColors.recording, const Color(0xFFE2A75C));
    expect(EchoColors.jade, const Color(0xFF8FBBA9));
    expect(EchoColors.slate, const Color(0xFF97A1B2));
    expect(EchoColors.danger, const Color(0xFFB58585));
    expect(EchoColors.dangerInk, const Color(0xFF945151));
    expect(EchoColors.paper, const Color(0xFFF1EEE8));
    expect(EchoColors.night, const Color(0xFF0D1015));
    expect(EchoColors.speakerPalette, hasLength(5));
    expect(EchoColors.recordingDeep, const Color(0xFFC98F45));
    expect(EchoColors.recordingInk, const Color(0xFF8A5F26));
    expect(EchoColors.recordingOn, const Color(0xFF221809));
    expect(EchoColors.jadeDeep, const Color(0xFF477462));
    expect(EchoColors.slateInk, const Color(0xFF626C7D));
  });
}
