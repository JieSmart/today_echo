/// 界面主题：Material 3，橄榄绿主色 + 录音中红橙状态色，亮/暗两套。
library;

import 'package:flutter/material.dart';

/// 品牌色与状态色的唯一定义处。
abstract final class EchoColors {
  /// 主色：橄榄绿。
  static const seed = Color(0xFF5B7C3E);

  /// 录音中状态色：红橙。
  static const recording = Color(0xFFC9412E);

  /// 失败徽标用的红。
  static const error = Color(0xFFB3261E);
}

/// 构建亮/暗两套 [ThemeData]。
abstract final class EchoTheme {
  static ThemeData light() => _build(Brightness.light);

  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(seedColor: EchoColors.seed, brightness: brightness);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    );
  }
}
