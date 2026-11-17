/// 打字光标（原型 .caret：1.5px 竖线 1.1s 闪烁），partial 行末尾的「还在写」
/// 指示。今日页时间线与 HUD 悬浮窗共用。
///
/// 「减少动态效果」时静止常亮（否则 pumpAndSettle / 测试永不结束）。
library;

import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// 打字光标，见库注释。颜色取当前主色调的 onSurface 档（与文字同源）。
final class BlinkingCaret extends StatefulWidget {
  const BlinkingCaret({super.key});

  @override
  State<BlinkingCaret> createState() => _BlinkingCaretState();
}

class _BlinkingCaretState extends State<BlinkingCaret> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final caret = Container(
      width: 1.5,
      height: 14,
      margin: const EdgeInsets.only(left: 2),
      color: context.echo.accentOnSurface,
    );
    if (reduce) {
      return caret;
    }
    return FadeTransition(
      opacity: Tween<double>(
        begin: 1,
        end: 0,
      ).animate(CurvedAnimation(parent: _controller, curve: const Interval(0.55, 1.0))),
      child: caret,
    );
  }
}
