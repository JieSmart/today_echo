/// 片段详情页：回放（优先降噪版，可切换）+ 文字稿（点击句子定位播放、当前句高亮）。
///
/// 环 10（TECH §3.7）：加载指示换 `prism.ActivityIndicator`、Tooltip 换
/// `prism.Tooltip`。
/// 环 11（TECH §3.8）全 Prism：Scaffold+AppBar → `PrismScaffold`+`ScaffoldBar`
/// +`AppBar`（返回键 = Prism Glyph）；播放条 = `prism.IconButton.filled` +
/// `prism.Slider(divisions:)`（定位按秒吸附，拖动出标签）；操作排（音源切换 +
/// 倍速）= `prism.TonalButtonGroup`（UI.md §4.5 成组）；文字稿行 = `ListRow`
/// 插槽 + `PressSurface`（tint 按压、当前句 primaryContainer 淡底）。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:prism_ui/icons/icons.dart' as icons;
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../../l10n/app_localizations.dart';
import '../../playback/audio_playback.dart';
import '../../providers/providers.dart';
import '../../theme/theme.dart';
import '../../widgets/format.dart';
import '../../widgets/speaker_timeline.dart';

/// 可选的倍速档位。
const speedOptions = [1.0, 1.5, 2.0];

/// 无填充透明色：本文件是纯 widgets 层，取不到 Material `Colors`
/// （3.50 起 Colors 只在 material 库，不引回）；等价常量替代，
/// 裸色值集中在定义处（UI.md §3.2 例外）。
const _transparent = Color(0x00000000);

/// 播放来源。
enum AudioSourceKind { denoised, original }

/// 片段详情页。
final class SegmentDetailPage extends ConsumerStatefulWidget {
  const SegmentDetailPage({required this.recordingId, this.initialSeek = Duration.zero, super.key});

  final String recordingId;

  /// 从搜索跳转进来时的初始定位。
  final Duration initialSeek;

  @override
  ConsumerState<SegmentDetailPage> createState() => _SegmentDetailPageState();
}

final class _SegmentDetailPageState extends ConsumerState<SegmentDetailPage> {
  AudioPlayback? _player;
  AudioSourceKind _source = AudioSourceKind.denoised;
  double _speed = 1.0;
  Duration _position = Duration.zero;
  Duration? _duration;
  bool _playing = false;
  StreamSubscription<void>? _positionSub;
  StreamSubscription<void>? _durationSub;
  StreamSubscription<void>? _playingSub;

  Recording? _recording;

  @override
  void initState() {
    super.initState();
    EchoLog.debug('页面', '进入片段详情页（${echoShortId(widget.recordingId)}）');
    _loadRecording();
  }

  Future<void> _loadRecording() async {
    final Recording? recording;
    try {
      recording = await ref.read(recordingRepositoryProvider).byId(widget.recordingId);
    } catch (error, stackTrace) {
      EchoLog.error('页面', '片段详情加载片段失败（${echoShortId(widget.recordingId)}）', error, stackTrace);
      rethrow;
    }
    if (!mounted || recording == null) {
      if (recording == null) {
        EchoLog.warning('页面', '片段详情找不到片段（${echoShortId(widget.recordingId)}）');
      }
      return;
    }
    EchoLog.debug(
      '页面',
      '片段详情已加载（${echoShortId(widget.recordingId)}，状态=${recording.status.name}，'
          '时长=${recording.duration.inSeconds}s）',
    );
    setState(() => _recording = recording);
    if (recording.denoisedPath == null) {
      _source = AudioSourceKind.original;
    }
    await _setupPlayer();
  }

  String? get _currentPath => _recording == null
      ? null
      : _source == AudioSourceKind.denoised
      ? _recording!.denoisedPath
      : _recording!.rawPath;

  Future<void> _setupPlayer() async {
    final path = _currentPath;
    final old = _player;
    if (path == null) {
      EchoLog.warning('页面', '片段详情无可用音频，播放器不建（${echoShortId(widget.recordingId)}）');
      return;
    }
    EchoLog.debug('页面', '片段详情装载播放器（${echoShortId(widget.recordingId)}，音源=${_source.name}）');
    final player = ref.read(audioPlaybackFactoryProvider)();
    setState(() {
      _player = player;
      _position = Duration.zero;
      _duration = null;
      _playing = false;
    });
    _positionSub = player.position.listen((p) {
      if (mounted) {
        setState(() => _position = p);
      }
    });
    _durationSub = player.duration.listen((d) {
      if (mounted) {
        setState(() => _duration = d);
      }
    });
    _playingSub = player.playing.listen((p) {
      if (mounted) {
        setState(() => _playing = p);
      }
    });
    await player.load(path);
    await player.setSpeed(_speed);
    if (widget.initialSeek > Duration.zero) {
      // 带定位跳入（搜索命中 / 卡片进度带点选）即从该时刻开始播放——
      // 用户点的是「从这里听」，不该再让他找一遍播放键。
      await player.seek(widget.initialSeek);
      await player.play();
    }
    unawaited(old?.dispose());
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    EchoLog.debug('页面', '离开片段详情页（${echoShortId(widget.recordingId)}）');
    unawaited(_positionSub?.cancel());
    unawaited(_durationSub?.cancel());
    unawaited(_playingSub?.cancel());
    unawaited(_player?.dispose());
    super.dispose();
  }

  Future<void> _toggleSource(AudioSourceKind kind) async {
    if (kind == _source) {
      return;
    }
    EchoLog.info('界面', '片段详情切换音源：${kind.name}（${echoShortId(widget.recordingId)}）');
    setState(() => _source = kind);
    await _setupPlayer();
  }

  Future<void> _cycleSpeed() async {
    final next = speedOptions[(speedOptions.indexOf(_speed) + 1) % speedOptions.length];
    EchoLog.info('界面', '片段详情切换倍速：$next×（${echoShortId(widget.recordingId)}）');
    setState(() => _speed = next);
    await _player?.setSpeed(next);
  }

  Future<void> _togglePlay() async {
    final player = _player;
    if (player == null) {
      return;
    }
    EchoLog.debug('界面', '片段详情${_playing ? '暂停' : '播放'}（${echoShortId(widget.recordingId)}）');
    if (_playing) {
      await player.pause();
    } else {
      await player.play();
    }
  }

  Future<void> _seekTo(Duration position) async {
    final player = _player;
    if (player != null) {
      await player.seek(position);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final transcriptAsync = ref.watch(transcriptProvider(widget.recordingId));
    ref.listen(transcriptProvider(widget.recordingId), (_, next) {
      if (next.hasError) {
        EchoLog.error(
          '页面',
          '片段详情读取文字稿失败（${echoShortId(widget.recordingId)}）',
          next.error,
          next.stackTrace,
        );
      }
    });

    return prism.PrismScaffold(
      bar: _bar(context, title: l10n.segmentDetail),
      body: SafeArea(
        // PrismScaffold 已把 bar 高度写进 body 的 MediaQuery 顶部 inset，
        // 这里只保底部系统避让，不再叠 SafeArea(top)。
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_recording != null) ...[
                  _RecordingMeta(recording: _recording!),
                  const SizedBox(height: 12),
                ],
                _PlayerBar(
                  playing: _playing,
                  position: _position,
                  duration: _duration ?? const Duration(minutes: 1),
                  source: _source,
                  hasDenoised: _recording?.denoisedPath != null,
                  speed: _speed,
                  enabled: _player != null,
                  onTogglePlay: _togglePlay,
                  onSeek: _seekTo,
                  onSourceChanged: _toggleSource,
                  onSpeedChanged: _cycleSpeed,
                ),
                const SizedBox(height: 16),
                transcriptAsync.when(
                  loading: () => Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: prism.ActivityIndicator(size: 24, semanticLabel: l10n.loading),
                    ),
                  ),
                  error: (error, _) => Center(child: Text('${l10n.loadFailed}: $error')),
                  data: (transcript) => transcript == null || transcript.utterances.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Text(l10n.noTranscript),
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // 说话人进度带：点 / 拖任意位置就地 seek，播放头跟随进度。
                            SpeakerTimeline(
                              utterances: transcript.utterances,
                              total: _recording?.duration ?? transcript.utterances.last.end,
                              position: _position,
                              onSeek: _seekTo,
                            ),
                            const SizedBox(height: 12),
                            _TranscriptList(
                              utterances: transcript.utterances,
                              position: _position,
                              playing: _playing,
                              onSeek: _seekTo,
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 子页顶栏：返回键 + 标题（Prism 卡片转场推入，UI.md §4.1）。
  PreferredSizeWidget _bar(BuildContext context, {required String title}) {
    final l10n = AppLocalizations.of(context)!;
    return prism.ScaffoldBar(
      isCompact: prism.ScaffoldSurface.of(context).isCompact,
      listenable: const AlwaysStoppedAnimation(false),
      loading: const AlwaysStoppedAnimation(false),
      builder: (_) => prism.AppBar(
        leading: prism.IconButton(
          tooltip: l10n.back,
          onPressed: () {
            EchoLog.debug('界面', '片段详情点击返回');
            Navigator.of(context).maybePop();
          },
          icon: const icons.GlyphIcon(icons.Glyphs.chevronBack),
        ),
        title: Text(title),
      ),
    );
  }
}

/// 片段元信息行：时间段（开始 – 结束）与总时长，等宽数字与卡片头部同款。
final class _RecordingMeta extends StatelessWidget {
  const _RecordingMeta({required this.recording});

  final Recording recording;

  @override
  Widget build(BuildContext context) {
    final scheme = prism.ColorScheme.of(context);
    final style = prism.AppTextStyle.caption1
        .of(context)
        .copyWith(
          color: scheme.onSurfaceVariant,
          fontFamily: EchoFonts.mono,
          fontFeatures: const [FontFeature.tabularFigures()],
        );
    return Row(
      children: [
        Text(
          '${formatClock(recording.startedAt)} – ${formatClock(recording.endedAt)}',
          style: style,
        ),
        const SizedBox(width: 12),
        Text(formatDuration(recording.duration), style: style),
      ],
    );
  }
}

final class _PlayerBar extends StatelessWidget {
  const _PlayerBar({
    required this.playing,
    required this.position,
    required this.duration,
    required this.source,
    required this.hasDenoised,
    required this.speed,
    required this.enabled,
    required this.onTogglePlay,
    required this.onSeek,
    required this.onSourceChanged,
    required this.onSpeedChanged,
  });

  final bool playing;
  final Duration position;
  final Duration duration;
  final AudioSourceKind source;
  final bool hasDenoised;
  final double speed;
  final bool enabled;
  final Future<void> Function() onTogglePlay;
  final Future<void> Function(Duration) onSeek;
  final Future<void> Function(AudioSourceKind) onSourceChanged;
  final Future<void> Function() onSpeedChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          children: [
            Row(
              children: [
                prism.IconButton.filled(
                  tooltip: playing ? l10n.pause : l10n.play,
                  onPressed: enabled ? onTogglePlay : null,
                  icon: Icon(
                    playing ? LucideIcons.pause : LucideIcons.play,
                    semanticLabel: playing ? l10n.pause : l10n.play,
                  ),
                ),
                Expanded(
                  child: prism.Slider(
                    value: position.inMilliseconds.clamp(0, duration.inMilliseconds).toDouble(),
                    max: duration.inMilliseconds == 0 ? 1 : duration.inMilliseconds.toDouble(),
                    // 播放定位按秒吸附（divisions 非空时拖动出标签），
                    // 时长未知（0）时不设档位。
                    divisions: duration.inMilliseconds <= 0 ? null : _seekDivisions(duration),
                    label: formatDuration(position),
                    onChanged: enabled ? (v) => onSeek(Duration(milliseconds: v.round())) : null,
                  ),
                ),
                Text(
                  '${formatDuration(position)} / ${formatDuration(duration)}',
                  style: prism.AppTextStyle.caption1.of(context),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // 操作排（UI.md §4.5 成组）：音源切换 + 倍速；无降噪文件时
            // 「降噪版」禁用（对比度下降但不消失），「原始」保持可用。
            // 选中态 = 激活项前导勾选 glyph（TonalButton 无 selected 参数，
            // 业务选择状态由父级持有，6c47901 button.dart:359-367）。
            prism.TonalButtonGroup(
              children: [
                prism.TonalButton(
                  label: l10n.denoisedAudio,
                  glyph: source == AudioSourceKind.denoised ? icons.Glyphs.check : null,
                  onPressed: hasDenoised ? () => onSourceChanged(AudioSourceKind.denoised) : null,
                ),
                prism.TonalButton(
                  label: l10n.originalAudio,
                  glyph: source == AudioSourceKind.original ? icons.Glyphs.check : null,
                  onPressed: () => onSourceChanged(AudioSourceKind.original),
                ),
                prism.Tooltip(
                  message: l10n.playbackSpeed,
                  child: prism.TonalButton(
                    label: '${speed.toStringAsFixed(speed == speed.roundToDouble() ? 0 : 1)}x',
                    onPressed: onSpeedChanged,
                  ),
                ),
              ],
            ),
            if (!hasDenoised && source == AudioSourceKind.original) ...[
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  l10n.noDenoisedHint,
                  style: prism.AppTextStyle.caption2.of(context).copyWith(color: scheme.outline),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// 定位档位数：按秒一档（与 [prism.Slider] 的吸附粒度一致）。
  static int _seekDivisions(Duration duration) => duration.inSeconds > 1 ? duration.inSeconds : 1;
}

/// 说话人标签颜色（按编号循环取色，保证对比度使用 container 色）。
Color speakerColor(BuildContext context, int speaker) {
  final scheme = prism.ColorScheme.of(context);
  final palette = [
    scheme.primaryContainer,
    scheme.secondaryContainer,
    scheme.tertiaryContainer,
    scheme.surfaceContainerHighest,
  ];
  return palette[(speaker - 1) % palette.length];
}

final class _TranscriptList extends StatelessWidget {
  const _TranscriptList({
    required this.utterances,
    required this.position,
    required this.playing,
    required this.onSeek,
  });

  final List<Utterance> utterances;
  final Duration position;
  final bool playing;
  final Future<void> Function(Duration) onSeek;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    return Column(
      children: [
        for (var i = 0; i < utterances.length; i++)
          Builder(
            builder: (context) {
              final utterance = utterances[i];
              final isCurrent =
                  playing &&
                  !position.isNegative &&
                  position >= utterance.start &&
                  position < utterance.end;
              // 行式列表（UI.md §4.2）：ListRow 纯布局 + PressSurface
              // 按压反馈；当前句 = primaryContainer 淡底（旧 ListTile
              // 高亮语义不变）。
              return prism.PressSurface(
                fill: isCurrent ? scheme.primaryContainer.withValues(alpha: 0.5) : _transparent,
                shape: prism.AppShape.all(prism.AppCorner.md),
                look: prism.PressLook.tint,
                onPressed: () => onSeek(utterance.start),
                child: prism.ListRow(
                  alignment: prism.ListRowAlignment.top,
                  leading: Text(
                    formatDuration(utterance.start),
                    style: prism.AppTextStyle.caption1
                        .of(context)
                        .copyWith(
                          color: scheme.onSurfaceVariant,
                          fontFamily: EchoFonts.mono,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                  ),
                  title: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (utterance.speaker case final speaker?)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                              color: speakerColor(context, speaker),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              l10n.speaker(speaker),
                              style: prism.AppTextStyle.caption2
                                  .of(context)
                                  .copyWith(fontSize: 10.5, height: 1.4),
                            ),
                          ),
                        ),
                      Expanded(
                        child: Text(utterance.text, style: prism.AppTextStyle.body.of(context)),
                      ),
                    ],
                  ),
                  trailing: prism.Tooltip(
                    message: l10n.playThisLine,
                    child: Icon(
                      isCurrent ? LucideIcons.pause : LucideIcons.play,
                      size: 16,
                      color: scheme.outline,
                      semanticLabel: l10n.playThisLine,
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}
