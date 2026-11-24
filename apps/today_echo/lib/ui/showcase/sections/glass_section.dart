/// 样张 §8 玻璃对照区（样张页的核心价值，showcase-spec §8）。
///
/// 8.1 玻璃开（standard）/ 关并排对照：两侧布局完全一致，只差
/// `LiquidGlassScope.enabled`（证明玻璃只是质感差异不是布局差异）；
/// 8.2 ultra 档对照（分色等完整光学效果）；8.3 玻璃作用域内一枚 Switch
/// （按压拇指镜片效果只在开档出现）；8.4 降级说明位。
///
/// 对照区自管 scope（8.1/8.2 显式传 standard/ultra，showcase-spec §8 注）；
/// 其余区块跟随全局档位（PrismApp.liquidGlass）。
library;

import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../theme/theme.dart';
import '../showcase_state.dart';

/// §8 玻璃对照区。
Widget glassSection(BuildContext context, ShowcaseState state, VoidCallback refresh) {
  final scheme = prism.ColorScheme.of(context);

  return prism.generateSection(
    title: '8 · 玻璃对照区',
    items: [
      // 8.1 开 / 关并排：同一布局两遍，左 standard 玻璃、右平面卡片。
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _GlassPaneDemo(
              label: '玻璃开（standard）',
              enabled: true,
              quality: prism.LiquidGlassQuality.standard,
              child: const _PaneContent(),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _GlassPaneDemo(label: '玻璃关', enabled: false, child: const _PaneContent()),
          ),
        ],
      ),
      // 8.2 ultra 档对照：与 standard 的分色/光学差异可见。
      _GlassPaneDemo(
        label: '玻璃开（ultra）',
        enabled: true,
        quality: prism.LiquidGlassQuality.ultra,
        child: const _PaneContent(),
      ),
      // 8.3 玻璃控件：镜片效果只在玻璃开档出现；关档无异常。
      _GlassPaneDemo(
        label: '玻璃作用域内开关',
        enabled: true,
        quality: prism.LiquidGlassQuality.standard,
        child: _GlassSwitch(state: state, refresh: refresh),
      ),
      // 8.4 降级说明位：设备不支持 shader 时自动「只磨砂不折射」（M1）。
      Text(
        '设备不支持 shader 滤镜时，库内自动降级为「只磨砂不折射」，'
        '无报错、观感可接受——真机走查对照（M1）。',
        style: prism.AppTextStyle.caption1.of(context).copyWith(color: scheme.onSurfaceVariant),
      ),
    ],
    footer:
        '开侧可见霜化/折射/边缘亮线，关侧为平面卡片，两侧内容完全一致；'
        'ultra 与 standard 的分色/光学差异可见；玻璃开关镜片效果只在开档出现；'
        '降级无报错、观感可接受',
  );
}

/// 8.1/8.2 单侧玻璃 pane 演示：scope + host + 彩色样本图 + 叠放内容。
final class _GlassPaneDemo extends StatelessWidget {
  const _GlassPaneDemo({
    required this.label,
    required this.enabled,
    this.quality,
    required this.child,
  });

  final String label;
  final bool enabled;

  /// 不传时按库默认（对照区显式传 standard/ultra，showcase-spec §8 注）。
  final prism.LiquidGlassQuality? quality;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = prism.ColorScheme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: prism.AppTextStyle.caption1.of(context).copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 6),
        prism.LiquidGlassScope(
          enabled: enabled,
          quality: quality ?? prism.LiquidGlassQuality.ultra,
          child: prism.LiquidGlassHost(
            enabled: enabled,
            child: SizedBox(
              height: 150,
              child: Stack(
                children: [
                  // 彩色样本图（自绘：暗底 + 语义色圆点，为折射提供对比）。
                  const Positioned.fill(child: CustomPaint(painter: _ColorSamplePainter())),
                  Center(
                    child: prism.LiquidGlass(
                      style: prism.LiquidGlassStyle.regular(scheme),
                      borderRadius: BorderRadius.circular(14),
                      child: SizedBox(width: 170, child: child),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// pane 内容：标题 + 摘要（两侧完全一致，证明玻璃只是质感差异）。
final class _PaneContent extends StatelessWidget {
  const _PaneContent();

  @override
  Widget build(BuildContext context) {
    final scheme = prism.ColorScheme.of(context);
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '玻璃 pane',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: prism.AppTextStyle.body.of(context, emphasized: true),
          ),
          const SizedBox(height: 2),
          Text(
            '浮层上的液态玻璃质感，内容保持一致。',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: prism.AppTextStyle.caption1.of(context).copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// 8.3 玻璃作用域内一枚 Switch：开档按压拇指有镜片效果。
final class _GlassSwitch extends StatelessWidget {
  const _GlassSwitch({required this.state, required this.refresh});

  final ShowcaseState state;
  final VoidCallback refresh;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              '玻璃内开关',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: prism.AppTextStyle.body.of(context, emphasized: true),
            ),
          ),
          const SizedBox(width: 8),
          prism.Switch(
            key: const Key('showcase-glass-switch'),
            value: state.glassSwitch,
            semanticLabel: '玻璃内开关',
            onChanged: (v) {
              state.glassSwitch = v;
              refresh();
            },
          ),
        ],
      ),
    );
  }
}

/// 玻璃对照样本图：夜墨底 + 语义色圆点（琥珀/青瓷/青灰/危险，无库绿库橙）。
final class _ColorSamplePainter extends CustomPainter {
  const _ColorSamplePainter();

  static const _colors = [
    EchoColors.recording,
    EchoColors.jade,
    EchoColors.slate,
    EchoColors.danger,
    EchoColors.recordingDeep,
    EchoColors.jadeDeep,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = EchoColors.night);
    final paint = Paint();
    for (var i = 0; i < _colors.length; i++) {
      paint.color = _colors[i];
      canvas.drawCircle(
        Offset(size.width * (0.15 + 0.17 * (i % 4)), size.height * (0.2 + 0.3 * (i ~/ 4))),
        14 + (i % 3) * 5,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_ColorSamplePainter oldDelegate) => false;
}
