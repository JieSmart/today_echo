/// 打字光标（原型 .caret：1.5px 蓝竖线 1.1s 闪烁），partial 行末尾的「还在
/// 写」指示。今日页时间线与 HUD 悬浮窗共用。
///
/// 「减少动态效果」时静止常亮（否则 pumpAndSettle / 测试永不结束）。
library;

import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../theme/theme.dart';

/// 打字光标，见库注释。蓝 = 录制与主动语义（UI.md §2.2a 显式色，深/亮
/// 档取 EchoColors 对应变体）。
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
    final dark = prism.Theme.brightnessOf(context) == Brightness.dark;
    final caret = Container(
      width: 1.5,
      height: 14,
      margin: const EdgeInsets.only(left: 2),
      // 蓝 = primary 族 Ink 档（UI.md §2.2a 显式色）。
      color: dark ? EchoColors.recording : EchoColors.recordingInk,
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
