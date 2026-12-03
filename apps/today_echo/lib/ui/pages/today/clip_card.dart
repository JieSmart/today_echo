/// 片段卡片：描边块 + 展开/收起文字稿 + 三分类操作。
/// 状态徽标随 TriageStatus 变色（青瓷=确认、蓝=待确认、青灰=处理中、红=最近删除）。
/// 展开态的说话人进度带就地播放：点 / 拖任意位置从该时刻出声，不跳页
/// （2026-10-23 用户走查：不要打开新页面，就在这里播放）；「回放」按钮仍进详情页。
/// 交互基准：docs/今日回响 产品设计原型/app/screens-today.jsx 的 ClipCard。
///
/// 环 5 起全 Prism：卡片表面 = SurfaceLevel.card token + outlineVariant
/// 描边；头部按压 = PressSurface（tint）；时长 = MetaChip（UI.md §4.2
/// trailing 放 MetaChip 时长）；处理中/重转写转圈 = ActivityIndicator；
/// 危险动作按钮 `style` 传 dangerInk 显式色（§2.2a，不用 destructive）。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../../l10n/app_localizations.dart';
import '../../../services/triage_service.dart' show isTriageAutoRetrying, isTriageRetryNote;
import '../../playback/audio_playback.dart';
import '../../providers/providers.dart';
import '../../theme/theme.dart';
import '../../widgets/format.dart';
import '../../widgets/speaker_timeline.dart';
import '../../widgets/triage_badge.dart';
import '../segment/segment_detail_page.dart';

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
    EchoLog.info('界面', '片段卡片重新转写（${echoShortId(recordingId)}）');
    final states = ref.read(clipRetranscribeStateProvider.notifier);
    states.start(recordingId);
    try {
      await ref.read(retranscribeClipProvider)(recordingId);
      EchoLog.info('界面', '片段重新转写完成（${echoShortId(recordingId)}）');
      states.succeed(recordingId);
    } catch (error, stackTrace) {
      EchoLog.error('页面', '片段重新转写失败（${echoShortId(recordingId)}）', error, stackTrace);
      states.fail(recordingId, '$error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    final dark = prism.Theme.brightnessOf(context) == Brightness.dark;
    final recording = widget.recording;
    final transcriptAsync = ref.watch(transcriptProvider(recording.id));
    ref.listen(transcriptProvider(recording.id), (_, next) {
      if (next.hasError) {
        EchoLog.error(
          '页面',
          '片段卡片读取文字稿失败（${echoShortId(recording.id)}）',
          next.error,
          next.stackTrace,
        );
      }
    });
    // 其他卡开始播放时本卡让位（build 里监听，与组件生命周期同步）。
    ref.listen(nowPlayingCardIdProvider, (_, next) => _yieldPlayback(next));

    final surface = prism.SurfaceLevel.card.colorOf(scheme);
    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: prism.AppRadius.all(prism.AppCorner.md),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        children: [
          // 头部：时间区间 + 状态徽标；标题 + 元信息。整块可点展开/收起，
          // 按压反馈走 Prism tint（无 Material 祖先依赖）。
          prism.PressSurface(
            fill: surface,
            shape: prism.AppShape.all(prism.AppCorner.md),
            look: prism.PressLook.tint,
            onPressed: () {
              // 收起即暂停：进度带藏起来了，声音没理由继续。
              if (_expanded) {
                _player?.pause();
              }
              EchoLog.debug('界面', '片段卡片${_expanded ? '收起' : '展开'}（${echoShortId(recording.id)}）');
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
                          style: prism.AppTextStyle.caption1
                              .of(context)
                              .copyWith(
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
                    style: prism.AppTextStyle.body
                        .of(context)
                        .copyWith(fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      // 时长 = MetaChip（UI.md §4.2 trailing 元数据小标签）。
                      prism.MetaChip(label: formatDuration(recording.duration)),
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
          if (_expanded) ...[
            prism.Divider(height: 1, thickness: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(17, 13, 17, 15),
              child: _buildBody(context, transcriptAsync, l10n, scheme, dark),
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
    prism.ColorScheme scheme,
    bool dark,
  ) {
    final recording = widget.recording;
    // 本卡的重转写状态（running/error）；只在已确认正事的操作区用到。
    final retranscribe = ref.watch(clipRetranscribeStateProvider)[recording.id];
    final caption1 = prism.AppTextStyle.caption1.of(context);
    if (recording.status == ProcessingStatus.failed) {
      // 失败：给原因和「重试」，不要一直显示「正在区分说话人」。
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                LucideIcons.triangleAlert,
                size: 14,
                color: dark ? EchoColors.danger : EchoColors.dangerInk,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  l10n.processFailed(recording.error ?? l10n.unknownError),
                  style: caption1.copyWith(color: dark ? EchoColors.danger : EchoColors.dangerInk),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(left: 23),
            child: prism.OutlinedButton.icon(
              key: const Key('retry-processing'),
              onPressed: () {
                EchoLog.info('界面', '片段卡片重试处理（${echoShortId(recording.id)}）');
                ref.read(pipelineControllerProvider).runNow();
              },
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
              prism.ActivityIndicator(
                size: 13,
                color: dark ? EchoColors.jade : EchoColors.jadeDeep,
                semanticLabel: l10n.statusProcessing,
              ),
              const SizedBox(width: 9),
              Expanded(child: Text(l10n.processingNote, style: caption1)),
            ],
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 22),
            child: Text(l10n.processingNote2, style: caption1),
          ),
        ],
      );
    }
    return transcriptAsync.maybeWhen(
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(12),
          child: prism.ActivityIndicator(size: 16, semanticLabel: '正在加载文字稿'),
        ),
      ),
      orElse: () => const SizedBox.shrink(),
      data: (transcript) {
        if (transcript == null || transcript.utterances.isEmpty) {
          return Text(l10n.noTranscript, style: caption1.copyWith(color: scheme.onSurfaceVariant));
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
                    Icon(
                      LucideIcons.triangleAlert,
                      size: 13,
                      color: dark ? EchoColors.recording : EchoColors.recordingInk,
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(recording.triageNote!, style: caption1)),
                  ],
                ),
              ),
            // 说话人进度带：点 / 拖任意位置就地在卡内播放，不跳页。
            // 播放键常驻最前（未播过点它 = 从头播），带右端等宽数字给出
            // 当前进度 / 总时间（2026-10-23 用户走查）。
            Row(
              children: [
                // 播放/暂停键：IconButton（40×40 命中区，触控下限达标）。
                prism.IconButton(
                  key: const Key('card-play-toggle'),
                  tooltip: _playing ? l10n.pause : l10n.play,
                  style: prism.ButtonStyle.from(
                    iconSize: 13,
                    padding: const EdgeInsets.all(3),
                    minimumSize: const Size.square(40),
                    maximumSize: const Size.square(40),
                    shape: prism.AppShape.all(prism.AppCorner.xs),
                  ),
                  onPressed: () {
                    EchoLog.debug(
                      '界面',
                      '片段卡片${_playing ? '暂停' : '播放'}（${echoShortId(recording.id)}）',
                    );
                    if (_playing) {
                      unawaited(_player?.pause());
                    } else {
                      unawaited(_playFrom(_position));
                    }
                  },
                  icon: Icon(
                    _playing ? LucideIcons.pause : LucideIcons.play,
                    size: 13,
                    color: scheme.onSurfaceVariant,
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
                    style: prism.AppTextStyle.caption2
                        .of(context)
                        .copyWith(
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
                  prism.OutlinedButton.icon(
                    key: const Key('confirm-clip'),
                    onPressed: () {
                      EchoLog.info('界面', '片段卡片确认正事（${echoShortId(recording.id)}）');
                      unawaited(
                        ref.read(triageActionsProvider).confirm(recording.id).catchError((
                          Object error,
                          StackTrace stackTrace,
                        ) {
                          EchoLog.error(
                            '页面',
                            '确认片段失败（${echoShortId(recording.id)}）',
                            error,
                            stackTrace,
                          );
                          Error.throwWithStackTrace(error, stackTrace);
                        }),
                      );
                    },
                    // 确认 = 青瓷语义显式色（§2.2a，不走 successContainer 库绿）。
                    style: prism.ButtonStyle(
                      foregroundColor: WidgetStateProperty.all(
                        dark ? EchoColors.jade : EchoColors.jadeDeep,
                      ),
                      side: WidgetStateProperty.all(
                        BorderSide(color: dark ? EchoColors.jade : EchoColors.jadeDeep),
                      ),
                    ),
                    icon: const Icon(LucideIcons.check, size: 12),
                    label: Text(l10n.confirmClip),
                  ),
                  prism.OutlinedButton.icon(
                    key: const Key('reject-clip'),
                    onPressed: () {
                      EchoLog.info('界面', '片段卡片判为非正事（${echoShortId(recording.id)}）');
                      unawaited(
                        ref.read(triageActionsProvider).reject(recording.id).catchError((
                          Object error,
                          StackTrace stackTrace,
                        ) {
                          EchoLog.error(
                            '页面',
                            '判为非正事失败（${echoShortId(recording.id)}）',
                            error,
                            stackTrace,
                          );
                          Error.throwWithStackTrace(error, stackTrace);
                        }),
                      );
                    },
                    // 删除 = dangerInk 显式色（§2.2a，不用 destructive 库红）。
                    style: _dangerButtonStyle(dark),
                    icon: const Icon(LucideIcons.trash2, size: 12),
                    label: Text(l10n.rejectClip),
                  ),
                  // 自动重试暂停后，用户检查完 Key / 网络可手动重试判定。
                  if (recording.triageNote?.contains('已暂停自动重试') ?? false)
                    prism.OutlinedButton.icon(
                      key: const Key('retry-triage'),
                      onPressed: () async {
                        EchoLog.info('界面', '片段卡片重试判定（${echoShortId(recording.id)}）');
                        try {
                          await ref.read(triageActionsProvider).retryTriage(recording.id);
                          await ref.read(triageReprocessProvider)();
                        } catch (error, stackTrace) {
                          EchoLog.error(
                            '页面',
                            '重试判定失败（${echoShortId(recording.id)}）',
                            error,
                            stackTrace,
                          );
                          rethrow;
                        }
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
                  prism.OutlinedButton.icon(
                    key: const Key('unconfirm-clip'),
                    onPressed: () {
                      EchoLog.info('界面', '片段卡片反悔为待确认（${echoShortId(recording.id)}）');
                      unawaited(
                        ref.read(triageActionsProvider).unconfirm(recording.id).catchError((
                          Object error,
                          StackTrace stackTrace,
                        ) {
                          EchoLog.error(
                            '页面',
                            '反悔为待确认失败（${echoShortId(recording.id)}）',
                            error,
                            stackTrace,
                          );
                          Error.throwWithStackTrace(error, stackTrace);
                        }),
                      );
                    },
                    icon: const Icon(LucideIcons.undo2, size: 12),
                    label: Text(l10n.recoverClip),
                  ),
                  prism.OutlinedButton.icon(
                    key: const Key('reject-confirmed-clip'),
                    onPressed: () {
                      EchoLog.info('界面', '片段卡片（已确认）判为非正事（${echoShortId(recording.id)}）');
                      unawaited(
                        ref.read(triageActionsProvider).reject(recording.id).catchError((
                          Object error,
                          StackTrace stackTrace,
                        ) {
                          EchoLog.error(
                            '页面',
                            '判为非正事失败（${echoShortId(recording.id)}）',
                            error,
                            stackTrace,
                          );
                          Error.throwWithStackTrace(error, stackTrace);
                        }),
                      );
                    },
                    style: _dangerButtonStyle(dark),
                    icon: const Icon(LucideIcons.trash2, size: 12),
                    label: Text(l10n.rejectClip),
                  ),
                  // 重新转写：用当前模型档位/远程 ASR 设置重跑转写并覆盖旧文字稿
                  //（老模型转写质量差时手动补救）；运行中禁用并转圈。
                  prism.OutlinedButton.icon(
                    key: const Key('retranscribe-clip'),
                    onPressed: (retranscribe?.running ?? false)
                        ? null
                        : () => _startRetranscribe(recording.id),
                    icon: (retranscribe?.running ?? false)
                        ? prism.ActivityIndicator(
                            size: 12,
                            color: dark ? EchoColors.slate : EchoColors.slateInk,
                            semanticLabel: l10n.retranscribing,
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
                  style: caption1.copyWith(color: dark ? EchoColors.danger : EchoColors.dangerInk),
                ),
              ],
            ],
          ],
        );
      },
    );
  }

  /// 危险动作按钮样式：dangerInk 前景 + 半透明 danger 描边（UI.md §2.2a）。
  prism.ButtonStyle _dangerButtonStyle(bool dark) {
    final fg = dark ? EchoColors.danger : EchoColors.dangerInk;
    return prism.ButtonStyle(
      foregroundColor: WidgetStateProperty<Color?>.fromMap({
        WidgetState.disabled: fg.withValues(alpha: 0.38),
        WidgetState.any: fg,
      }),
      side: WidgetStateProperty<BorderSide?>.fromMap({
        WidgetState.disabled: BorderSide(color: fg.withValues(alpha: 0.2)),
        WidgetState.any: BorderSide(color: EchoColors.danger.withValues(alpha: 0.45)),
      }),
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
    final l10n = AppLocalizations.of(context)!;
    final dark = prism.Theme.brightnessOf(context) == Brightness.dark;
    // 重试中 = 青灰语义显式色；暂停重试 = 蓝（需用户动手）。
    final color = retrying
        ? (dark ? EchoColors.slate : EchoColors.slateInk)
        : (dark ? EchoColors.recording : EchoColors.recordingInk);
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
            prism.ActivityIndicator(
              size: 10,
              color: dark ? EchoColors.slate : EchoColors.slateInk,
              semanticLabel: l10n.statusRetrying,
            )
          else
            Icon(LucideIcons.circlePause, size: 10, color: color),
          const SizedBox(width: 5),
          Text(
            retrying ? l10n.statusRetrying : l10n.statusRetryPaused,
            style: prism.AppTextStyle.caption2.of(context).copyWith(color: color, fontSize: 10.5),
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
    final scheme = prism.ColorScheme.of(context);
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
            style: prism.AppTextStyle.caption2
                .of(context)
                .copyWith(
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
                style: prism.AppTextStyle.caption2
                    .of(context)
                    .copyWith(color: speakerColor, fontSize: 10.5),
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(child: Text(line.text, style: prism.AppTextStyle.caption1.of(context))),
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
    return prism.TextButton.icon(
      key: Key('play-$recordingId'),
      onPressed: () {
        EchoLog.info('界面', '片段卡片打开详情页（${echoShortId(recordingId)}）');
        Navigator.of(context).push(
          prism.CardPageRoute<void>(builder: (_) => SegmentDetailPage(recordingId: recordingId)),
        );
      },
      icon: const Icon(LucideIcons.play, size: 12),
      label: Text(l10n.playRecording),
    );
  }
}
