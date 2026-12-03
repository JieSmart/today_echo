/// 录制 HUD 小窗：主窗口收起后的常驻迷你界面（监听 / 录制状态 + 波形 +
/// 滚动实时转写 + 「结束本段」按钮 + 「打开主窗口」）。整个 HUD 可点击恢复
/// 主窗口，
/// 也可整窗拖动（[onStartDrag] 在 pan 起手时触发 AppKit 的
/// performWindowDragWithEvent:，去边框后无标题栏的替代移动方式）。
///
/// 环 12 起视觉重贴 Prism token（TECH §3.9 / UI.md §2.2a、§3.1、§4.9）：
/// HUD 永远暗色（PrismApp themeMode: dark），悬浮块 = Prism 玻璃 pane
/// （`LiquidGlass` + `LiquidGlassStyle.regular`，圆角 AppCorner.md）；透明
/// 窗采不到桌面壁纸（M3），无真模糊，壁纸经半透明 tint 透出（DESIGN
/// §5.2）。语义色显式走 §2.2a 通道——蓝（录制·主动）出现在录制点呼吸 /
/// 录制计时 / 置顶态 pin，青瓷（监听·确认）只出现在监听点；无库默认
/// 绿/橙。自绘波形保留（换 token，见 live_waveform.dart）。
///
/// 状态行最右的置顶开关（pin / pinOff）：默认置顶 = 现状行为，点击经
/// [onPinnedChanged] 回调原生窗口 level（浮在普通窗之上 ↔ 普通层）。本地
/// 状态会话内保持（窗口一次创建 + show/hide 复用），重启回默认。
///
/// 「滚动实时转写」：数据来自 [liveTranscriptProvider]（引擎的流式识别），
/// 贴底自动滚到最新行、partial 行亮色 + 打字光标（与主窗「今天」页时间线
/// 同口径）；空时显示占位文案。用户可上滚回看（暂停跟随），回到底部恢复
/// 自动跟随。
///
/// 窗口形态（2026-11-09 重写）：本组件渲染进 desktop_multi_window 的
/// 独立 HUD 子窗（同进程独立 engine，见 ui/hud/hud_sub_app.dart 与
/// platform/desktop 的守护/协议），不再是主窗收起形态。窗口无边框、
/// 背景透明、默认置顶（floating level，pin 可切）、整窗可拖。
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../l10n/app_localizations.dart';
import '../providers/providers.dart';
import '../theme/theme.dart';
import '../widgets/blinking_caret.dart';
import '../widgets/format.dart';
import '../widgets/live_waveform.dart';

/// HUD 状态点的尺寸（比状态卡的 10px 再小一号，适配紧凑窗）。
const _dotSize = 8.0;

/// HUD 外观（2026-11-25 真玻璃试点）：原生侧在 Flutter view 底下垫
/// NSVisualEffectView（hudWindow 材质，behindWindow——系统合成器实时采样
/// 窗口背后的桌面并模糊，Electron vibrancy 同款机制，Dart 采不到 backdrop
/// 的 M3 缺口由原生补上）。Flutter 这边只画内容 + 纱 + 描边：夜墨
/// `EchoColors.night` 压到 0.70 alpha 当纱（2026-11-25 用户定档 0.7），
/// 压对比保文字可读，玻璃模糊仍隐约透出；描边 `onSurface` 低 alpha。
const _hudFillAlpha = 0.70;
const _hudRadius = prism.AppCorner.md;

/// 字幕区滚底判定阈值：距底部 [kHudStickBottomPx] 以内视为「贴底」，
/// 新行/partial 更新时自动滚底；用户上滚离开该范围后暂停跟随，回到底
/// 部恢复（与主窗时间线同口径的跟随策略）。
const kHudStickBottomPx = 24.0;

/// 录制 HUD 小窗。
final class LiveHud extends ConsumerStatefulWidget {
  const LiveHud({super.key, required this.onRestoreMain, this.onStartDrag, this.onPinnedChanged});

  /// 右下「打开主窗口」按钮恢复主窗口的回调。
  final VoidCallback onRestoreMain;

  /// 拖动（pan）起手回调：经窗口私有通道触发 AppKit performDrag
  /// （整窗可拖是唯一的移动方式，原生接线见 macos/Runner/
  /// MainFlutterWindow.swift 的 startDrag handler）。
  final VoidCallback? onStartDrag;

  /// 置顶开关翻转回调：true = 浮在普通窗口之上（默认），false = 普通层。
  /// 生产接线经窗口私有通道改 NSWindow.level（见 hud_sub_app.dart）。
  final ValueChanged<bool>? onPinnedChanged;

  @override
  ConsumerState<LiveHud> createState() => _LiveHudState();
}

// 呼吸控制器随录制状态反复建/拆（停止后再录制要建第二个），必须用
// TickerProviderStateMixin：SingleTickerProviderStateMixin 一生只发一个
// ticker，旧控制器 dispose 后也不重置，第二次建即抛 multiple tickers。
final class _LiveHudState extends ConsumerState<LiveHud> with TickerProviderStateMixin {
  Timer? _ticker;
  AnimationController? _breath;

  /// 置顶开关（默认置顶 = 现状行为；窗口一次创建 + show/hide 复用，
  /// 会话内保持，重启回默认）。每次开始监听（stopped → 非 stopped）
  /// 强制回到置顶（用户 2026-11-25 拍板），之后可随时手动关掉。
  bool _pinned = true;

  /// 上一次渲染见过的相位（null = 尚未见过事件），用于识别「开始监听」
  /// 的 stopped → 非 stopped 转移以重置置顶。
  RecorderPhase? _lastPhase;

  /// 字幕区滚动：贴底时自动滚到最新行；用户上滚（离开 [kHudStickBottomPx]
  /// 范围）后暂停跟随，手动回到底部恢复。
  final _scroll = ScrollController();
  bool _stickToBottom = true;

  /// 上次渲染的字幕签名（行数 + 末尾行文本 + partial 标记），用于判定
  /// 「内容变化了需要重滚」；空串表示空流。
  String _lastSignature = '';

  @override
  void initState() {
    super.initState();
    EchoLog.info(EchoTag.hud, 'HUD 界面挂载');
    // 用户手动滚动：滚到距底部 kHudStickBottomPx 以内视为贴底（恢复
    // 自动跟随），离开则暂停跟随。
    _scroll.addListener(() {
      final position = _scroll.position;
      if (!position.hasContentDimensions) {
        return;
      }
      final distance = position.maxScrollExtent - position.pixels;
      _stickToBottom = distance <= kHudStickBottomPx;
    });
  }

  @override
  void dispose() {
    EchoLog.info(EchoTag.hud, 'HUD 界面卸载');
    _scroll.dispose();
    _ticker?.cancel();
    _breath?.dispose();
    super.dispose();
  }

  void _togglePinned() {
    setState(() => _pinned = !_pinned);
    EchoLog.info(EchoTag.hud, 'HUD 用户${_pinned ? '置顶' : '取消置顶'}');
    widget.onPinnedChanged?.call(_pinned);
  }

  /// 每次开始监听（stopped → 非 stopped）重置置顶为开：窗口复用会记住
  /// 上一次的取消置顶（原生 level 与 Dart 状态都不复位），用户要求每轮
  /// 监听都从置顶开始。首帧（_lastPhase == null）不重置——HUD engine
  /// 重启快照恢复监听态时窗口本来就是新建的 floating，无需再推。
  ///
  /// 在 build 里只改字段 + 异步推原生（不 setState：pin 图标状态与
  /// 字段一致，下一帧自然生效；channel 推送是尽力而为的副作用）。
  void _syncPinOnListenStart(RecorderStatus status) {
    final started = _lastPhase == RecorderPhase.stopped && status.phase != RecorderPhase.stopped;
    _lastPhase = status.phase;
    if (started && !_pinned) {
      _pinned = true;
      EchoLog.info(EchoTag.hud, '开始新一轮监听，置顶自动恢复');
      widget.onPinnedChanged?.call(true);
    }
  }

  /// 同步录制期的驱动：计时每秒 tick，蓝点呼吸循环。
  ///
  /// 在 build 里调用，只做字段增删不 setState（build 由状态流本身触发）；
  /// 呼吸动画不叠加 setState，点颜色经 AnimatedBuilder 局部重建。
  /// 「减少动态效果」开启时不启动呼吸（测试 pumpAndSettle 也能结束）。
  void _syncAnimation(RecorderStatus status) {
    final recording = status.phase == RecorderPhase.recording;
    if (recording && _ticker == null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) {
          setState(() {});
        }
      });
    } else if (!recording && _ticker != null) {
      _ticker?.cancel();
      _ticker = null;
    }

    final shouldBreath = recording && !MediaQuery.disableAnimationsOf(context);
    if (shouldBreath && _breath == null) {
      _breath = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
        ..repeat(reverse: true);
    } else if (!shouldBreath && _breath != null) {
      final controller = _breath!;
      _breath = null;
      controller.dispose();
    }
  }

  /// 状态点：录制中且有呼吸动画时用 AnimatedBuilder 插值蓝 ↔ 蓝深。
  Widget _dot(Color restingColor, Color pressedColor) {
    final breath = _breath;
    if (breath == null) {
      return Container(
        key: const Key('hud-status-dot'),
        width: _dotSize,
        height: _dotSize,
        decoration: BoxDecoration(color: restingColor, shape: BoxShape.circle),
      );
    }
    return AnimatedBuilder(
      key: const Key('hud-status-dot'),
      animation: breath,
      builder: (context, _) => Container(
        width: _dotSize,
        height: _dotSize,
        decoration: BoxDecoration(
          color: Color.lerp(restingColor, pressedColor, breath.value),
          shape: BoxShape.circle,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    final dark = prism.Theme.brightnessOf(context) == Brightness.dark;
    final status = ref.watch(recorderStatusProvider).value ?? RecorderStatus.stopped;
    _syncAnimation(status);
    _syncPinOnListenStart(status);

    // 语义色（UI.md §2.2a 显式通道 + §3.1 迁移表）：录制 = 蓝
    // （recording 本色 / recordingDeep 呼吸档，亮色用 Ink 档保对比度），
    // 监听 = 青瓷（亮色用 jadeDeep）；其余状态回到中性灰。HUD 生产环境
    // 永远暗色，dark 分支为测试壳与未来亮壳兜底。
    final (String title, Widget dot, Color accentText) = switch (status.phase) {
      RecorderPhase.recording => (
        l10n.recorderRecording,
        _dot(
          dark ? EchoColors.recording : EchoColors.recordingDeep,
          dark ? EchoColors.recordingDeep : EchoColors.recording,
        ),
        dark ? EchoColors.recording : EchoColors.recordingInk,
      ),
      RecorderPhase.listening => (
        l10n.recorderListening,
        _dot(dark ? EchoColors.jade : EchoColors.jadeDeep, scheme.outlineVariant),
        dark ? EchoColors.jade : EchoColors.jadeDeep,
      ),
      RecorderPhase.paused => (
        l10n.recorderPaused,
        _dot(scheme.outlineVariant, scheme.outlineVariant),
        scheme.onSurfaceVariant,
      ),
      RecorderPhase.stopped => (
        l10n.recorderStopped,
        _dot(scheme.outlineVariant, scheme.outlineVariant),
        scheme.onSurfaceVariant,
      ),
    };

    // 全部实时转写行（时间升序）；空流时显示占位文案。partial 行（还在
    // 增长的那一句）用亮色 + 打字光标，已定稿行用次级色——与主窗「今天」
    // 页时间线同口径（DESIGN 灯下誊写：颜色是状态不是装饰）。
    final utterances = ref.watch(liveTranscriptProvider).value ?? const <LiveUtterance>[];

    // 内容变化（行数或末尾 partial 行文本）且当前贴底时，下一帧滚到最新
    // 行；用户上滚离开底部后暂停跟随，手动回到底部恢复。
    final signature = utterances.isEmpty
        ? ''
        : '${utterances.length}:${utterances.last.text}:${utterances.last.partial}';
    if (signature != _lastSignature) {
      _lastSignature = signature;
      if (_stickToBottom) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scroll.hasClients) {
            _scroll.jumpTo(_scroll.position.maxScrollExtent);
          }
        });
      }
    }

    return MouseRegion(
      // 本体只剩整窗拖动手感：点按不再挂动作，click 光标只留给按钮
      // （TextButton / IconButton 自带）。
      cursor: SystemMouseCursors.move,
      child: GestureDetector(
        key: const Key('live-hud'),
        // 玻璃 pane 是 RenderProxyBox（不自行命中，只透传命中的子级）——
        // 默认 deferToChild 会让 pane 空白处的拖动落空；opaque 让整个
        // HUD 区域都能起手拖动（整窗可拖），不改下方 tap/pan 竞技场。
        behavior: HitTestBehavior.opaque,
        // 竞技场语义：no-op tap 必须在场。原地松手时竞技场没有胜者，sweep
        // 把胜利判给第一个成员——tap 不在场时 pan 会被判胜，点一下本体
        // 也会触发一次拖动通道（2026-11-11 门禁实测）。tap 在场保证原地
        // 松手 = 无动作；位移超 slop 后 pan 照常抢在 up 前胜出拖窗；
        // 恢复主窗只走右下「打开主窗口」按钮（2026-11-11 用户定：别
        // 「点哪儿都回主窗」）；按钮自身的 tap（结束本段 / 打开主窗口 /
        // 置顶开关）在无位移时照常胜出，从按钮上起手拖动也会拖窗——
        // 整窗可拖。
        onTap: () {},
        onPanStart: (_) => widget.onStartDrag?.call(),
        // 自绘圆角描边块（真玻璃试点）：系统 NSVisualEffectView 在底下出
        // 模糊与材质色（见文件头 _hudFillAlpha 注释），这里只叠夜墨纱
        // 0.70 + 1px 描边。
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: EchoColors.night.withValues(alpha: _hudFillAlpha),
            borderRadius: BorderRadius.circular(_hudRadius),
            border: Border.all(color: scheme.onSurface.withValues(alpha: 0.18), width: 1),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ① 状态行：状态点 + 标题 + （录制中的）等宽大号计时
                // + 最右置顶开关。
                Row(
                  children: [
                    dot,
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: prism.AppTextStyle.subheadline
                            .of(context, emphasized: true)
                            .copyWith(color: scheme.onSurface),
                      ),
                    ),
                    if (status.phase == RecorderPhase.recording && status.segmentStartedAt != null)
                      Text(
                        // clock.now()：走 package:clock 的 zone clock，测试
                        // （fakeAsync）里随 pump 推进，可断言计时递增。
                        formatDuration(clock.now().difference(status.segmentStartedAt!)),
                        key: const Key('hud-timer'),
                        // 计时数字：等宽 + tabular figures，页面级显式样式
                        // （UI.md §2.3 计时/数字读数用 JetBrains Mono）。
                        style: TextStyle(
                          fontSize: 22,
                          height: 1.2,
                          fontWeight: FontWeight.w600,
                          color: accentText,
                          fontFamily: EchoFonts.mono,
                          fontFamilyFallback: EchoFonts.monoFallback,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    const SizedBox(width: 4),
                    // 置顶开关（DESIGN §4.10 HUD）：默认置顶，点击切换
                    // 窗口 level。蓝 = 置顶中（主动语义），灰 = 未置顶。
                    prism.IconButton(
                      key: const Key('hud-pin-toggle'),
                      tooltip: _pinned ? l10n.hudPinOffTooltip : l10n.hudPinOnTooltip,
                      onPressed: _togglePinned,
                      style: prism.ButtonStyle.from(
                        iconSize: 13,
                        padding: const EdgeInsets.all(3),
                        minimumSize: const Size.square(28),
                        maximumSize: const Size.square(28),
                        shape: prism.AppShape.all(prism.AppCorner.xs),
                        foregroundColor: _pinned ? scheme.primary : scheme.onSurfaceVariant,
                      ),
                      icon: Transform.rotate(
                        // 斜 45°（头朝右上、尖朝左下）的置顶图标更符合
                        // 「钉住」的直觉（用户 2026-11-24 反馈：竖放怪）。
                        angle: math.pi / 4,
                        child: Icon(
                          _pinned ? LucideIcons.pin : LucideIcons.pinOff,
                          size: 13,
                          semanticLabel: _pinned ? l10n.hudPinOffTooltip : l10n.hudPinOnTooltip,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                // ② 实时电平波形（监听/录制中显示，暂停/停止隐藏）。
                const LiveWaveform(height: 26),
                const SizedBox(height: 8),
                // ③ 实时转写滚动区（降级：空流时占位文案）；暂停时优先
                // 显示暂停原因一行小字（HUD 不展示波形，原因要留在视野里）。
                // 贴底自动滚到最新行，用户上滚可回看（见 _scroll 监听）。
                Expanded(
                  child: status.phase == RecorderPhase.paused && status.pauseReason != null
                      ? Text(
                          l10n.pauseReason(status.pauseReason!),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: prism.AppTextStyle.caption1
                              .of(context)
                              .copyWith(color: scheme.onSurfaceVariant),
                        )
                      : utterances.isEmpty
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              LucideIcons.messageSquareText,
                              size: 13,
                              color: scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                l10n.hudTranscriptPlaceholder,
                                style: prism.AppTextStyle.caption1
                                    .of(context)
                                    .copyWith(color: scheme.onSurfaceVariant),
                              ),
                            ),
                          ],
                        )
                      : ListView.builder(
                          key: const Key('hud-transcript'),
                          controller: _scroll,
                          padding: EdgeInsets.zero,
                          // 行距 4（与旧 Column 一致）；partial 行亮色 +
                          // 光标，定稿行次级色。
                          itemCount: utterances.length,
                          itemBuilder: (context, index) {
                            final line = utterances[index];
                            return Padding(
                              padding: EdgeInsets.only(top: index > 0 ? 4 : 0),
                              child: Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: line.text,
                                      style: TextStyle(
                                        color: line.partial
                                            ? scheme.onSurface
                                            : scheme.onSurfaceVariant,
                                      ),
                                    ),
                                    if (line.partial)
                                      const WidgetSpan(
                                        alignment: PlaceholderAlignment.middle,
                                        child: BlinkingCaret(),
                                      ),
                                  ],
                                ),
                                key: Key('hud-transcript-$index'),
                                style: prism.AppTextStyle.caption1.of(context),
                              ),
                            );
                          },
                        ),
                ),
                // ④ 底部按钮行：左侧「结束本段」（仅录制中出现，收尾当前
                // 片段不打断监听），右侧恢复主窗口（恢复的唯一入口）。
                // 「停止监听」不放 HUD：一次误触 = 之后所有天静默无录音，
                // 代价过高（托盘菜单与主窗已有入口，BACKLOG W4）。
                // 「结束本段」包 Wrap：textScaler 放大时按按钮折行，不横向
                // 溢出（270 紧凑窗）。
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (status.phase == RecorderPhase.recording)
                            prism.TextButton.icon(
                              key: const Key('hud-finish-segment'),
                              style: prism.ButtonStyle.from(
                                // 紧凑窗按钮（桌面下 Prism 按钮默认即
                                // compact 密度，这里只收紧水平内边距）。
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                                foregroundColor: scheme.onSurfaceVariant,
                              ),
                              onPressed: () {
                                EchoLog.info(EchoTag.hud, 'HUD 点击「结束本段」');
                                unawaited(
                                  ref.read(recorderControllerProvider).finishSegment().catchError((
                                    Object error,
                                    StackTrace stackTrace,
                                  ) {
                                    EchoLog.error(EchoTag.hud, 'HUD 结束本段失败', error, stackTrace);
                                    Error.throwWithStackTrace(error, stackTrace);
                                  }),
                                );
                              },
                              icon: Icon(
                                LucideIcons.square,
                                size: 14,
                                semanticLabel: l10n.finishSegment,
                              ),
                              label: Text(l10n.finishSegment),
                            ),
                        ],
                      ),
                    ),
                    prism.TextButton.icon(
                      key: const Key('hud-restore'),
                      style: prism.ButtonStyle.from(foregroundColor: scheme.onSurfaceVariant),
                      onPressed: () {
                        EchoLog.info(EchoTag.hud, 'HUD 点击「打开主窗口」');
                        widget.onRestoreMain();
                      },
                      icon: Icon(
                        LucideIcons.panelLeftOpen,
                        size: 14,
                        semanticLabel: l10n.openMainWindow,
                      ),
                      label: Text(l10n.openMainWindow),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
