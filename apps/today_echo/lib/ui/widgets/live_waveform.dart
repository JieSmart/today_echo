/// 录音状态卡里的实时电平波形：订阅引擎的电平流，滚动显示最近几秒的声音起伏。
///
/// - 监听中 / 录音中显示；停止 / 暂停时隐藏；
/// - 监听中用主色（Prism primary 族，seed 琥珀派生），录音中用录制档琥珀
///   （暗色本色 / 亮色 Ink 档，UI.md §3.1 自绘处显式色）；
/// - 无人声时也保持一条低矮的基线，让用户确认麦克风在工作。
/// 保留自绘换 token（UI.md §4.9）：柱色 = 琥珀族，几何常量 48/3/2/0.04/0.92。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../providers/providers.dart';
import '../theme/theme.dart';

/// 实时电平波形。
final class LiveWaveform extends ConsumerStatefulWidget {
  const LiveWaveform({super.key, this.height = 40});

  /// 波形区域高度。
  final double height;

  @override
  ConsumerState<LiveWaveform> createState() => _LiveWaveformState();
}

final class _LiveWaveformState extends ConsumerState<LiveWaveform> {
  static const _barCount = 48;
  static const _barWidth = 3.0;
  static const _barGap = 2.0;
  static const _floor = 0.04;
  static const _ceiling = 0.92;

  final _levels = List<double>.filled(_barCount, 0);
  StreamSubscription<double>? _subscription;

  @override
  void initState() {
    super.initState();
    _syncSubscription(ref.read(recorderLevelStreamProvider));
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  /// 电平流就绪后订阅；未就绪 / 已失效时清空波形。
  void _syncSubscription(Stream<double>? stream) {
    _subscription?.cancel();
    _subscription = null;
    if (stream == null) {
      if (_levels.any((l) => l != 0)) {
        setState(() => _levels.fillRange(0, _levels.length, 0));
      }
      return;
    }
    _subscription = stream.listen((double level) {
      if (!mounted) {
        return;
      }
      setState(() {
        for (var i = 1; i < _levels.length; i++) {
          _levels[i - 1] = _levels[i];
        }
        _levels[_levels.length - 1] = level.clamp(0.0, 1.0);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = prism.ColorScheme.of(context);
    final dark = prism.Theme.brightnessOf(context) == Brightness.dark;
    final phase = ref.watch(recorderStatusProvider).value?.phase ?? RecorderPhase.stopped;
    final visible = phase == RecorderPhase.listening || phase == RecorderPhase.recording;
    // 录音中 = 琥珀录制档（暗色本色 / 亮色 Ink 档保对比度）；监听中 =
    // scheme.primary（seed 琥珀派生的主题角色）。静默柱由 painter 用
    // onSurfaceVariant 淡化档绘制（UI.md §4.9）。
    final color = phase == RecorderPhase.recording
        ? (dark ? EchoColors.recording : EchoColors.recordingInk)
        : scheme.primary;

    if (!visible) {
      return const SizedBox.shrink();
    }
    return CustomPaint(
      key: const Key('live-waveform'),
      size: Size(double.infinity, widget.height),
      painter: _WaveformPainter(
        levels: List<double>.of(_levels),
        color: color,
        silentColor: scheme.onSurfaceVariant.withValues(alpha: 0.35),
        barWidth: _barWidth,
        barGap: _barGap,
        floor: _floor,
        ceiling: _ceiling,
      ),
    );
  }
}

/// 圆角竖条波形：最近一帧在最右，向左滚动，透明度随新旧递减形成拖尾。
/// 电平低于阈值（静默）的柱用 onSurfaceVariant 淡化档，有声柱用琥珀。
final class _WaveformPainter extends CustomPainter {
  _WaveformPainter({
    required this.levels,
    required this.color,
    required this.silentColor,
    required this.barWidth,
    required this.barGap,
    required this.floor,
    required this.ceiling,
  });

  final List<double> levels;
  final Color color;

  /// 静默柱色（UI.md §4.9：静默柱 = onSurfaceVariant 淡化档）。
  final Color silentColor;
  final double barWidth;
  final double barGap;
  final double floor;
  final double ceiling;

  /// 低于该电平视为静默（无声基线以上才算有声）。
  static const _voiceFloor = 0.1;

  @override
  void paint(Canvas canvas, Size size) {
    final barPaint = Paint()..style = PaintingStyle.fill;
    final radius = Radius.circular(barWidth / 2);
    for (var i = 0; i < levels.length; i++) {
      final x = size.width - barWidth - i * (barWidth + barGap);
      if (x < -barWidth) {
        break;
      }
      final level = levels[levels.length - 1 - i];
      // 平方根刻度贴近听感响度，并夹在 [floor, ceiling]（无声也有基线）。
      final scaled = level <= 0 ? 0.0 : level.clamp(0.0, 1.0);
      final normalized = floor + (ceiling - floor) * scaled;
      final barHeight = size.height * normalized;
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, (size.height - barHeight) / 2, barWidth, barHeight),
        radius,
      );
      // 越靠左越旧，透明度递减；静默柱另取淡化档色（比有声柱弱一档）。
      final base = level < _voiceFloor ? silentColor : color;
      barPaint.color = base.withValues(alpha: 0.3 + 0.7 * (1 - i / levels.length));
      canvas.drawRRect(rect, barPaint);
    }
  }

  @override
  bool shouldRepaint(_WaveformPainter old) => true;
}
