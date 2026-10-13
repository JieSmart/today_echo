/// 界面主题：非 Material 默认气质的自定义 ColorScheme——
/// 亮色是暖纸灰，暗色是深夜蓝黑；界面平时几乎无彩，
/// 红橙只留给「录音中」，靛紫只做交互选中态。
library;

import 'package:flutter/material.dart';

/// 品牌色与状态色的唯一定义处。
abstract final class EchoColors {
  /// 交互主色：靛紫（选中、链接、开关）。
  static const seed = Color(0xFF5B5BD6);

  /// 录音中状态色：红橙。界面里唯一的「正在发生」信号。
  static const recording = Color(0xFFC9412E);

  /// 失败徽标用的红。
  static const error = Color(0xFFB3261E);

  /// 亮色：暖纸灰底。
  static const paper = Color(0xFFF1EEE8);
  static const paperInk = Color(0xFF1C1B18);
  static const paperMuted = Color(0xFF6F6B63);
  static const paperHairline = Color(0x1A1C1B18);

  /// 暗色：深夜蓝黑底。
  static const night = Color(0xFF14161A);
  static const nightInk = Color(0xFFE8E6E1);
  static const nightMuted = Color(0xFF8A8F98);
  static const nightHairline = Color(0x14FFFFFF);

  /// 侧栏 / 分层底色：亮色就是暖纸本体（分层靠描边，不发灰发紫），
  /// 暗色比 night 略浅半档，替代 Material you 的 surfaceContainerLow 紫灰 tint。
  static const sidebarLight = paper;
  static const sidebarDark = Color(0xFF1B1E24);
}

/// 构建亮/暗两套 [ThemeData]。
abstract final class EchoTheme {
  static ThemeData light() => _build(Brightness.light);

  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: EchoColors.seed,
      brightness: brightness,
    ).copyWith(
      surface: dark ? EchoColors.night : EchoColors.paper,
      onSurface: dark ? EchoColors.nightInk : EchoColors.paperInk,
      onSurfaceVariant: dark ? EchoColors.nightMuted : EchoColors.paperMuted,
      outlineVariant: dark ? EchoColors.nightHairline : EchoColors.paperHairline,
      // 中和 Material you 的 tonal surface：分层一律用中性灰阶，
      // 亮色不发灰、暗色不发紫（侧栏等 surfaceContainerLow 消费处直接受益）。
      surfaceContainerLowest: dark ? EchoColors.night : EchoColors.paper,
      surfaceContainerLow: dark ? EchoColors.sidebarDark : EchoColors.sidebarLight,
      surfaceContainer: dark ? EchoColors.sidebarDark : Colors.white,
      surfaceContainerHigh: dark ? EchoColors.sidebarDark : Colors.white,
      surfaceContainerHighest: dark ? EchoColors.sidebarDark : Colors.white,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: dark ? EchoColors.night : EchoColors.paper,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: dark ? EchoColors.sidebarDark : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      dividerTheme: DividerThemeData(
        color: dark ? EchoColors.nightHairline : EchoColors.paperHairline,
        thickness: 1,
      ),
    );
  }
}
