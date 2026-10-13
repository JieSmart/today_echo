/// 「回响 · 极光」视觉：模型下载与首次引导专用的深夜底色、极光渐变与粗光环。
///
/// 只用在模型下载相关的页面上，App 其余页面仍是橄榄绿主题。光环是进度的唯一载体：
/// 粗环 + 柔光辉晕 + 渐变大数字；外圈虚线随下载缓慢转动，暗示「声音在扩散」。
/// 系统开启「减少动态效果」时外圈不转。
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 极光配色。
abstract final class Aurora {
  static const night = Color(0xFF0B0A1A);
  static const violetGlow = Color(0xFF3B1F8F);
  static const tealGlow = Color(0xFF0E6E8C);
  static const pink = Color(0xFFFF7AD9);
  static const violet = Color(0xFF8E7BFF);
  static const cyan = Color(0xFF4FD1E8);
  static const ink = Color(0xFFF4F2FF);
  static const muted = Color(0xFFCAC5EE);
  static const faint = Color(0xFF9D98C4);
  static const hairline = Color(0x14FFFFFF);
  static const warn = Color(0xFFFFC46B);
  static const danger = Color(0xFFFF6B7D);

  static const gradient = LinearGradient(colors: [pink, violet, cyan]);

  /// 选中态胶囊：比光环更深的紫红，保证上面的白字对比度 ≥ 4.5:1。
  static const selectedGradient = LinearGradient(colors: [Color(0xFF6A4FE8), Color(0xFFA43FC4)]);
  static const sweep = SweepGradient(
    colors: [pink, violet, cyan, pink],
    stops: [0, 0.45, 0.8, 1],
    transform: GradientRotation(-math.pi / 2),
  );

  /// 极光页面的主题：在深色底上使用的 Material 组件配色。
  static ThemeData theme(ThemeData base) {
    final scheme = ColorScheme.fromSeed(
      seedColor: violet,
      brightness: Brightness.dark,
    ).copyWith(surface: night, onSurface: ink, onSurfaceVariant: muted, primary: violet);
    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: night,
      textTheme: base.textTheme.apply(bodyColor: ink, displayColor: ink),
      dividerColor: hairline,
      iconTheme: const IconThemeData(color: ink),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: ink,
        titleTextStyle: TextStyle(color: ink, fontSize: 20, fontWeight: FontWeight.w600),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: ink, disabledForegroundColor: faint),
      ),
    );
  }
}

/// 深夜底 + 两团极光辉光的整屏背景。
final class AuroraBackground extends StatelessWidget {
  const AuroraBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(color: Aurora.night),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const _Glow(alignment: Alignment(-0.7, -0.9), color: Aurora.violetGlow),
          const _Glow(alignment: Alignment(0.9, 0.95), color: Aurora.tealGlow),
          child,
        ],
      ),
    );
  }
}

final class _Glow extends StatelessWidget {
  const _Glow({required this.alignment, required this.color});

  final Alignment alignment;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: alignment,
            radius: 1.1,
            colors: [color, color.withValues(alpha: 0)],
            stops: const [0, 0.6],
          ),
        ),
      ),
    );
  }
}

/// 进度光环：[progress] 为 0–1；为 null 时表示「检查中」，光环做无限慢转。
final class AuroraRing extends StatefulWidget {
  const AuroraRing({super.key, required this.progress, required this.child, this.size = 320});

  final double? progress;
  final Widget child;
  final double size;

  @override
  State<AuroraRing> createState() => _AuroraRingState();
}

final class _AuroraRingState extends State<AuroraRing> with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) {
      _spin.stop();
    } else if (!_spin.isAnimating) {
      _spin.repeat();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final target = widget.progress;
    return SizedBox.square(
      dimension: widget.size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: target ?? 0.18),
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
        builder: (context, value, child) => AnimatedBuilder(
          animation: _spin,
          builder: (context, child) => CustomPaint(
            painter: _RingPainter(
              progress: value,
              spin: _spin.value,
              indeterminate: target == null,
            ),
            child: child,
          ),
          child: child,
        ),
        child: Center(child: widget.child),
      ),
    );
  }
}

final class _RingPainter extends CustomPainter {
  _RingPainter({required this.progress, required this.spin, required this.indeterminate});

  final double progress;
  final double spin;
  final bool indeterminate;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final stroke = size.width * 0.072;
    final r = size.width / 2 - stroke * 1.4;
    final rect = Rect.fromCircle(center: c, radius: r);

    // 外圈虚线：随时间慢转。
    final dashR = size.width / 2 - 2;
    final dash = Paint()
      ..color = Colors.white.withValues(alpha: 0.09)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    const dashes = 72;
    for (var i = 0; i < dashes; i++) {
      final a = (i / dashes + spin) * 2 * math.pi;
      final p1 = c + Offset(math.cos(a), math.sin(a)) * dashR;
      final p2 = c + Offset(math.cos(a), math.sin(a)) * (dashR - 4);
      canvas.drawLine(p1, p2, dash);
    }

    // 内圈细线。
    canvas.drawCircle(
      c,
      r - stroke * 1.25,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.08)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    // 轨道。
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.07)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );

    final sweep = (progress.clamp(0.0, 1.0)) * 2 * math.pi;
    if (sweep <= 0.001) return;
    final start = indeterminate ? spin * 2 * math.pi * 3 - math.pi / 2 : -math.pi / 2;
    final shader = SweepGradient(
      colors: const [Aurora.pink, Aurora.violet, Aurora.cyan, Aurora.pink],
      stops: const [0, 0.45, 0.8, 1],
      transform: GradientRotation(start),
    ).createShader(rect);

    // 辉晕。
    canvas.drawArc(
      rect,
      start,
      sweep,
      false,
      Paint()
        ..shader = shader
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, stroke * 0.6),
    );
    // 实环。
    canvas.drawArc(
      rect,
      start,
      sweep,
      false,
      Paint()
        ..shader = shader
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.spin != spin || old.indeterminate != indeterminate;
}

/// 渐变填色的文字（只用于光环中心的大数字）。
final class AuroraText extends StatelessWidget {
  const AuroraText(this.text, {super.key, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (bounds) => Aurora.gradient.createShader(bounds),
      child: Text(text, style: style.copyWith(color: Colors.white)),
    );
  }
}
