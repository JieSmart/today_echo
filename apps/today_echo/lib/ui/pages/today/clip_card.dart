/// 片段卡片：描边块 + 展开/收起文字稿 + 三分类操作。
/// 状态徽标随 TriageStatus 变色（青瓷=确认、琥珀=待确认、青灰=处理中、红=最近删除）。
/// 展开态的说话人进度带就地播放：点 / 拖任意位置从该时刻出声，不跳页
/// （2026-10-23 用户走查：不要打开新页面，就在这里播放）；「回放」按钮仍进详情页。
/// 交互基准：docs/今日回响 产品设计原型/app/screens-today.jsx 的 ClipCard。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../l10n/app_localizations.dart';
import '../../../services/triage_service.dart' show isTriageAutoRetrying, isTriageRetryNote;
import '../../playback/audio_playback.dart';
import '../../providers/providers.dart';
import '../../theme/theme.dart';
import '../../widgets/format.dart';
import '../../widgets/speaker_timeline.dart';
import '../../widgets/triage_badge.dart';

/// 片段卡片（「今天」时间线与「归置」共用）。
final class ClipCard extends ConsumerStatefulWidget {
  const ClipCard({super.key, required this.recording, this.showActions = true});

  final Recording recording;

  /// 是否显示三分类操作按钮（今天/归置页 true，搜索结果 false）。
  final bool showActions;

  @override
  ConsumerState<ClipCard> createState() => _ClipCardState();
}

final class _ClipCardState extends ConsumerState<ClipCard> {
  bool _expanded = false;

  // 卡内就地播放：播放器懒建（第一次点进度带才创建），组件销毁时拆除。
  // 收起只暂停（保留进度与已加载的播放器，再展开可原地续播）。
  AudioPlayback? _player;
  Future<void>? _loadFuture;
  bool _playing = false;
  Duration _position = Duration.zero;
  StreamSubscription<void>? _positionSub;
  StreamSubscription<void>? _playingSub;

  /// 互斥位 notifier 的引用缓存：dispose 里不能再用 ref（riverpod 3 禁止），
  /// 第一次播放时在挂载状态下取好，拆除时走这个字段。
  NowPlayingCardId? _playbackOwner;

  /// 卡内播放被其他卡片抢占时自行暂停（同一时刻只有一张卡出声）。
  void _yieldPlayback(String? nowPlayingId) {
    if (nowPlayingId != widget.recording.id && _playing) {
      unawaited(_player?.pause());
    }
  }

  /// 从 [at] 开始就地播放（降噪版优先，与详情页同源选择）。
  Future<void> _playFrom(Duration at) async {
    final recording = widget.recording;
    final path = recording.denoisedPath ?? recording.rawPath;
    if (path.isEmpty) {
      return;
    }
    if (_player == null) {
      _createPlayer();
      // seek 必须等 load 完成（just_audio 未装载不能定位）；缓存 load
      // Future，连点 / 拖动连发 seek 时共用同一次装载。
      _loadFuture = _player!.load(path);
    }
    await _loadFuture;
    _playbackOwner ??= ref.read(nowPlayingCardIdProvider.notifier);
    _playbackOwner!.claim(recording.id);
    await _player!.seek(at);
    await _player!.play();
  }

  void _createPlayer() {
    final player = ref.read(audioPlaybackFactoryProvider)();
    _player = player;
    _positionSub = player.position.listen((p) {
      if (mounted) {
        setState(() => _position = p);
      }
    });
    _playingSub = player.playing.listen((p) {
      if (mounted) {
        setState(() => _playing = p);
      }
    });
  }

  Future<void> _teardownPlayer() async {
    unawaited(_positionSub?.cancel());
    unawaited(_playingSub?.cancel());
    _positionSub = null;
    _playingSub = null;
    _loadFuture = null;
    final player = _player;
    _player = null;
    _playing = false;
    _position = Duration.zero;
    _playbackOwner?.releaseIf(widget.recording.id);
    await player?.dispose();
  }

  @override
  void dispose() {
    unawaited(_teardownPlayer());
    super.dispose();
  }

  /// 重新转写当前片段：维护每卡状态（running/error）并调用动作 provider。
  ///
  /// notifier 引用在挂载时取好缓存（dispose 后不能再用 ref，riverpod 3），
  /// 完成回调直接走缓存引用写状态。错误文案由 retranscribeClipProvider
  /// 包装成纯中文句子，这里原样落到卡片状态里展示。
  Future<void> _startRetranscribe(String recordingId) async {
    final states = ref.read(clipRetranscribeStateProvider.notifier);
    states.start(recordingId);
    try {
      await ref.read(retranscribeClipProvider)(recordingId);
      states.succeed(recordingId);
    } catch (error) {
      states.fail(recordingId, '$error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final recording = widget.recording;
    final transcriptAsync = ref.watch(transcriptProvider(recording.id));
    // 其他卡开始播放时本卡让位（build 里监听，与组件生命周期同步）。
    ref.listen(nowPlayingCardIdProvider, (_, next) => _yieldPlayback(next));

    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        children: [
          // 头部：时间区间 + 状态徽标；标题 + 元信息。
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () {
                // 收起即暂停：进度带藏起来了，声音没理由继续。
                if (_expanded) {
                  _player?.pause();
                }
                setState(() => _expanded = !_expanded);
              },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(17, 13, 17, 11),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        // Expanded：时间占满剩余空间（文字左对齐），徽标/
                        // 箭头推到卡内右缘。不要与 Spacer 并存——双 flex
                        // 会把剩余空间对半分，右缘元素悬在卡片中间。
                        Expanded(
                          child: Text(
                            '${formatClock(recording.startedAt)} – ${formatClock(recording.endedAt)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.labelMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontFamily: EchoFonts.mono,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                        if (recording.triage == TriageStatus.pending &&
                            isTriageRetryNote(recording.triageNote))
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: _RetryingChip(
                              retrying: isTriageAutoRetrying(recording.triageNote),
                            ),
                          ),
                        TriageBadge(status: recording.triage),
                        const SizedBox(width: 6),
                        Icon(
                          _expanded ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                          size: 14,
                          color: scheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    // 标题回退链：片段标题 → 文字稿首句 →（已完成 → 附注或
                    // 「无文字稿」/ 未完成 → 「处理中」）。处理完成的片段绝不
                    // 显示「处理中」——纯噪音片段无标题也无文字稿时曾长期
                    // 误示「处理中」（2026-10-19 第 3 轮走查 F1）。
                    Text(
                      recording.title ??
                          transcriptAsync.value?.utterances.firstOrNull?.text ??
                          (recording.status == ProcessingStatus.completed
                              ? (recording.triageNote ?? l10n.noTranscript)
                              : l10n.statusProcessing),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        _MetaItem(
                          icon: LucideIcons.clock,
                          label: formatDuration(recording.duration),
                          mono: true,
                        ),
                        const SizedBox(width: 12),
                        // 回放入口：进片段详情页的播放器（点击句子定位、倍速、
                        // 降噪/原始切换）。只要音频已写盘（recorded 起）就可回放。
                        _PlayButton(recordingId: recording.id),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_expanded) ...[
            Divider(height: 1, color: scheme.outlineVariant),
            Padding(
              padding: const EdgeInsets.fromLTRB(17, 13, 17, 15),
              child: _buildBody(context, transcriptAsync, l10n, scheme, text),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    AsyncValue<Transcript?> transcriptAsync,
    AppLocalizations l10n,
    ColorScheme scheme,
    TextTheme text,
  ) {
    final recording = widget.recording;
    // 本卡的重转写状态（running/error）；只在已确认正事的操作区用到。
    final retranscribe = ref.watch(clipRetranscribeStateProvider)[recording.id];
    if (recording.status == ProcessingStatus.failed) {
      // 失败：给原因和「重试」，不要一直显示「正在区分说话人」。
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(LucideIcons.triangleAlert, size: 14, color: EchoColors.danger),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  l10n.processFailed(recording.error ?? l10n.unknownError),
                  style: text.bodySmall?.copyWith(color: EchoColors.danger),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(left: 23),
            child: OutlinedButton.icon(
              key: const Key('retry-processing'),
              onPressed: () => ref.read(pipelineControllerProvider).runNow(),
              icon: const Icon(LucideIcons.refreshCw, size: 12),
              label: Text(l10n.retry),
            ),
          ),
        ],
      );
    }
    if (recording.status != ProcessingStatus.completed) {
      // 处理中：两行说明（原型 .clip-note）。
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(
                width: 13,
                height: 13,
                child: CircularProgressIndicator(strokeWidth: 2, color: EchoColors.jade),
              ),
              const SizedBox(width: 9),
              Expanded(child: Text(l10n.processingNote, style: text.bodySmall)),
            ],
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 22),
            child: Text(l10n.processingNote2, style: text.bodySmall),
          ),
        ],
      );
    }
    return transcriptAsync.maybeWhen(
      loading: () => const Center(
        child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()),
      ),
      orElse: () => const SizedBox.shrink(),
      data: (transcript) {
        if (transcript == null || transcript.utterances.isEmpty) {
          return Text(
            l10n.noTranscript,
            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (recording.triageNote != null && recording.triage == TriageStatus.pending)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(LucideIcons.triangleAlert, size: 13, color: context.echo.accentOnSurface),
                    const SizedBox(width: 8),
                    Expanded(child: Text(recording.triageNote!, style: text.bodySmall)),
                  ],
                ),
              ),
            // 说话人进度带：点 / 拖任意位置就地在卡内播放，不跳页。
            // 播放键常驻最前（未播过点它 = 从头播），带右端等宽数字给出
            // 当前进度 / 总时间（2026-10-23 用户走查）。
            Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  // InkWell 需要 Material 祖先，没有就点击抛错/静默失效。
                  child: Material(
                    color: Colors.transparent,
                    child: Tooltip(
                      message: _playing ? l10n.pause : l10n.play,
                      child: InkWell(
                        key: const Key('card-play-toggle'),
                        borderRadius: BorderRadius.circular(6),
                        onTap: () {
                          if (_playing) {
                            unawaited(_player?.pause());
                          } else {
                            unawaited(_playFrom(_position));
                          }
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(3),
                          child: Icon(
                            _playing ? LucideIcons.pause : LucideIcons.play,
                            size: 13,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: SpeakerTimeline(
                    utterances: transcript.utterances,
                    total: recording.duration,
                    position: _player == null ? null : _position,
                    onSeek: _playFrom,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 10),
                  child: Text(
                    '${formatDuration(_position)} / ${formatDuration(recording.duration)}',
                    style: text.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontFamily: EchoFonts.mono,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (final line in transcript.utterances)
              _TranscriptLine(line: line, startedAt: recording.startedAt),
            if (widget.showActions && recording.triage == TriageStatus.pending) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    key: const Key('confirm-clip'),
                    onPressed: () => ref.read(triageActionsProvider).confirm(recording.id),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: scheme.brightness == Brightness.dark
                          ? EchoColors.jade
                          : EchoColors.jadeDeep,
                      side: BorderSide(
                        color: scheme.brightness == Brightness.dark
                            ? EchoColors.jade
                            : EchoColors.jadeDeep,
                      ),
                    ),
                    icon: const Icon(LucideIcons.check, size: 12),
                    label: Text(l10n.confirmClip),
                  ),
                  OutlinedButton.icon(
                    key: const Key('reject-clip'),
                    onPressed: () => ref.read(triageActionsProvider).reject(recording.id),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: scheme.brightness == Brightness.dark
                          ? EchoColors.danger
                          : EchoColors.dangerInk,
                      side: BorderSide(color: EchoColors.danger.withValues(alpha: 0.45)),
                    ),
                    icon: const Icon(LucideIcons.trash2, size: 12),
                    label: Text(l10n.rejectClip),
                  ),
                  // 自动重试暂停后，用户检查完 Key / 网络可手动重试判定。
                  if (recording.triageNote?.contains('已暂停自动重试') ?? false)
                    OutlinedButton.icon(
                      key: const Key('retry-triage'),
                      onPressed: () async {
                        await ref.read(triageActionsProvider).retryTriage(recording.id);
                        await ref.read(triageReprocessProvider)();
                      },
                      icon: const Icon(LucideIcons.refreshCw, size: 12),
                      label: Text(l10n.retry),
                    ),
                ],
              ),
            ],
            if (widget.showActions && recording.triage == TriageStatus.confirmed) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  // 反悔：已确认可改回待确认或不是正事（产品定稿）。
                  OutlinedButton.icon(
                    key: const Key('unconfirm-clip'),
                    onPressed: () => ref.read(triageActionsProvider).unconfirm(recording.id),
                    icon: const Icon(LucideIcons.undo2, size: 12),
                    label: Text(l10n.recoverClip),
                  ),
                  OutlinedButton.icon(
                    key: const Key('reject-confirmed-clip'),
                    onPressed: () => ref.read(triageActionsProvider).reject(recording.id),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: scheme.brightness == Brightness.dark
                          ? EchoColors.danger
                          : EchoColors.dangerInk,
                      side: BorderSide(color: EchoColors.danger.withValues(alpha: 0.45)),
                    ),
                    icon: const Icon(LucideIcons.trash2, size: 12),
                    label: Text(l10n.rejectClip),
                  ),
                  // 重新转写：用当前模型档位/远程 ASR 设置重跑转写并覆盖旧文字稿
                  //（老模型转写质量差时手动补救）；运行中禁用并转圈。
                  OutlinedButton.icon(
                    key: const Key('retranscribe-clip'),
                    onPressed: (retranscribe?.running ?? false)
                        ? null
                        : () => _startRetranscribe(recording.id),
                    icon: (retranscribe?.running ?? false)
                        ? const SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(
                              strokeWidth: 1.6,
                              color: EchoColors.slate,
                            ),
                          )
                        : const Icon(LucideIcons.audioLines, size: 12),
                    label: Text(
                      (retranscribe?.running ?? false)
                          ? l10n.retranscribing
                          : l10n.retranscribeClip,
                    ),
                  ),
                ],
              ),
              // 重转写失败：不吞——旧稿还在，红字说明原因，按钮可再试。
              if (retranscribe?.error case final String error) ...[
                const SizedBox(height: 8),
                Text(
                  l10n.retranscribeFailed(error),
                  style: text.bodySmall?.copyWith(color: EchoColors.danger),
                ),
              ],
            ],
          ],
        );
      },
    );
  }
}

/// 「重试中」/「已暂停重试」小徽标（判定请求失败时）。
final class _RetryingChip extends StatelessWidget {
  const _RetryingChip({required this.retrying});

  /// false 表示自动重试已达上限，等用户检查配置。
  final bool retrying;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    final color = retrying ? EchoColors.slate : context.echo.accentOnSurface;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (retrying)
            const SizedBox(
              width: 10,
              height: 10,
              child: CircularProgressIndicator(strokeWidth: 1.6, color: EchoColors.slate),
            )
          else
            Icon(LucideIcons.circlePause, size: 10, color: color),
          const SizedBox(width: 5),
          Text(
            retrying ? l10n.statusRetrying : l10n.statusRetryPaused,
            style: text.labelSmall?.copyWith(color: color, fontSize: 10.5),
          ),
        ],
      ),
    );
  }
}

/// 一句转写行：`HH:mm:ss 说话人 N 文本`（等宽时间戳，说话人标签用低饱和循环色）。
final class _TranscriptLine extends StatelessWidget {
  const _TranscriptLine({required this.line, required this.startedAt});

  final Utterance line;
  final DateTime startedAt;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final at = startedAt.add(line.start);
    final speaker = line.speaker;
    // 编号已重排为连续 1..K，取模循环五色即可；旧代码的 clamp 会让 6 号以上
    // 全部撞同一个颜色（2026-10-19 第 3 轮走查 F5）。
    final speakerColor = speaker == null ? scheme.onSurfaceVariant : speakerPaletteColor(speaker);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            formatClock(at),
            style: text.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontFamily: EchoFonts.mono,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(width: 10),
          if (speaker != null) ...[
            Container(
              margin: const EdgeInsets.only(top: 3),
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                l10n.speakerLabel(speaker),
                style: text.labelSmall?.copyWith(color: speakerColor, fontSize: 10.5),
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(child: Text(line.text, style: text.bodySmall)),
        ],
      ),
    );
  }
}

/// 回放入口：小号描边播放按钮，进片段详情页的播放器。
final class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.recordingId});

  final String recordingId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: l10n.playRecording,
      child: InkWell(
        key: Key('play-$recordingId'),
        borderRadius: BorderRadius.circular(6),
        onTap: () => GoRouter.of(context).push('/segment/$recordingId'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.play, size: 12, color: scheme.onSurfaceVariant),
              const SizedBox(width: 5),
              Text(
                l10n.playRecording,
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 元信息小项（时钟 + 值）。
final class _MetaItem extends StatelessWidget {
  const _MetaItem({required this.icon, required this.label, this.mono = false});

  final IconData icon;
  final String label;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: scheme.onSurfaceVariant),
        const SizedBox(width: 5),
        Text(
          label,
          style: text.labelSmall?.copyWith(
            color: scheme.onSurfaceVariant,
            fontFamily: mono ? EchoFonts.mono : null,
          ),
        ),
      ],
    );
  }
}
