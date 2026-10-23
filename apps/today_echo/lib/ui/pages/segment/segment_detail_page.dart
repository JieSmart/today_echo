/// 片段详情页：回放（优先降噪版，可切换）+ 文字稿（点击句子定位播放、当前句高亮）。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../l10n/app_localizations.dart';
import '../../playback/audio_playback.dart';
import '../../providers/providers.dart';
import '../../theme/theme.dart';
import '../../widgets/format.dart';
import '../../widgets/speaker_timeline.dart';

/// 可选的倍速档位。
const speedOptions = [1.0, 1.5, 2.0];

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
    _loadRecording();
  }

  Future<void> _loadRecording() async {
    final recording = await ref.read(recordingRepositoryProvider).byId(widget.recordingId);
    if (!mounted || recording == null) {
      return;
    }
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
      return;
    }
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
    setState(() => _source = kind);
    await _setupPlayer();
  }

  Future<void> _cycleSpeed() async {
    final next = speedOptions[(speedOptions.indexOf(_speed) + 1) % speedOptions.length];
    setState(() => _speed = next);
    await _player?.setSpeed(next);
  }

  Future<void> _togglePlay() async {
    final player = _player;
    if (player == null) {
      return;
    }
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

    return Scaffold(
      appBar: AppBar(title: Text(l10n.segmentDetail)),
      body: SafeArea(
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
                  loading: () => const Center(
                    child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()),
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
}

/// 片段元信息行：时间段（开始 – 结束）与总时长，等宽数字与卡片头部同款。
final class _RecordingMeta extends StatelessWidget {
  const _RecordingMeta({required this.recording});

  final Recording recording;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final style = text.labelMedium?.copyWith(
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
    final scheme = Theme.of(context).colorScheme;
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
                IconButton.filled(
                  tooltip: playing ? l10n.pause : l10n.play,
                  onPressed: enabled ? onTogglePlay : null,
                  icon: Icon(
                    playing ? LucideIcons.pause : LucideIcons.play,
                    semanticLabel: playing ? l10n.pause : l10n.play,
                  ),
                ),
                Expanded(
                  child: Slider(
                    value: position.inMilliseconds.clamp(0, duration.inMilliseconds).toDouble(),
                    max: duration.inMilliseconds == 0 ? 1 : duration.inMilliseconds.toDouble(),
                    onChanged: enabled ? (v) => onSeek(Duration(milliseconds: v.round())) : null,
                  ),
                ),
                Text('${formatDuration(position)} / ${formatDuration(duration)}'),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                // 优先降噪版；没有降噪文件时只显示原始。
                SegmentedButton<AudioSourceKind>(
                  segments: [
                    ButtonSegment(
                      value: AudioSourceKind.denoised,
                      label: Text(l10n.denoisedAudio),
                      icon: const Icon(LucideIcons.check, size: 16),
                    ),
                    ButtonSegment(
                      value: AudioSourceKind.original,
                      label: Text(l10n.originalAudio),
                      icon: const Icon(LucideIcons.x, size: 16),
                    ),
                  ],
                  selected: {source},
                  onSelectionChanged: hasDenoised
                      ? (selection) => onSourceChanged(selection.first)
                      : null,
                ),
                Tooltip(
                  message: l10n.playbackSpeed,
                  child: OutlinedButton(
                    onPressed: onSpeedChanged,
                    child: Text(
                      '${speed.toStringAsFixed(speed == speed.roundToDouble() ? 0 : 1)}x',
                    ),
                  ),
                ),
              ],
            ),
            if (!hasDenoised && source == AudioSourceKind.original) ...[
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  l10n.denoisedAudio,
                  style: TextStyle(fontSize: 12, color: scheme.outline),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 说话人标签颜色（按编号循环取色，保证对比度使用 container 色）。
Color speakerColor(BuildContext context, int speaker) {
  final scheme = Theme.of(context).colorScheme;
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
    final scheme = Theme.of(context).colorScheme;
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
              return Material(
                color: isCurrent
                    ? scheme.primaryContainer.withValues(alpha: 0.5)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                child: ListTile(
                  onTap: () => onSeek(utterance.start),
                  leading: Text(
                    formatDuration(utterance.start),
                    style: Theme.of(context).textTheme.labelSmall,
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
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ),
                        ),
                      Expanded(child: Text(utterance.text)),
                    ],
                  ),
                  trailing: Tooltip(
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
