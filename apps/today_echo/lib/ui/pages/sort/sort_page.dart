/// 「归置」页：三分类的落地处——待确认（疑似正事，等你判定）与最近删除
/// （可恢复，到期彻底删除）。
/// 交互基准：docs/今日回响 产品设计原型/app/screens-sort.jsx。
///
/// 环 6 起全 Prism：页内 Tab 行 = `SegmentedControl`（标签带计数，UI.md
/// §4.4）；两列表 = 行式列表（`DecorationListItem` + `generateSection` 系，
/// UI.md §4.2，非卡片形态）；状态徽章 = `TriageBadge`（内部 TonalChip 显式
/// 语义色，§4.8）；到期倒计时 = 自绘危险色进度条（§2.2a 显式色）；危险
/// 按钮 `style` 传明暗配对 dangerInk/danger 前景色（不用 destructive）；
/// 彻底删除确认弹窗（环 10 起）= `showFloatingDialog` + `AlertDialog`。
/// 待确认行展开区有**行内就地播放条**（2026-10-23 用户走查「不要打开新
/// 页面，就在这里播放」；ClipCard 同套 AudioPlayback 模式，不推详情页）。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../../l10n/app_localizations.dart';
import '../../playback/audio_playback.dart';
import '../../providers/providers.dart';
import '../../theme/theme.dart';
import '../../widgets/format.dart';
import '../../widgets/page_layout.dart';
import '../../widgets/speaker_timeline.dart';
import '../../widgets/triage_badge.dart';

/// 归置页。
final class SortPage extends ConsumerStatefulWidget {
  const SortPage({super.key});

  @override
  ConsumerState<SortPage> createState() => _SortPageState();
}

final class _SortPageState extends ConsumerState<SortPage> {
  int _tab = 0; // 0 待确认 / 1 最近删除

  @override
  void initState() {
    super.initState();
    EchoLog.debug('页面', '进入「归置」页');
  }

  @override
  void dispose() {
    EchoLog.debug('页面', '离开「归置」页');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    final pending = ref.watch(pendingClipsProvider);
    final trashed = ref.watch(trashedClipsProvider);
    // 两条列表流的异步失败各记一条（归置页此前无错误分支）。
    ref.listen(pendingClipsProvider, (_, next) {
      if (next.hasError) {
        EchoLog.error('页面', '归置页待确认列表加载失败', next.error, next.stackTrace);
      }
    });
    ref.listen(trashedClipsProvider, (_, next) {
      if (next.hasError) {
        EchoLog.error('页面', '归置页最近删除列表加载失败', next.error, next.stackTrace);
      }
    });

    return SafeArea(
      child: PageFrame(
        child: PagePadding(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 页面标题（原型 .screen-head h2）：衬线页面级显式样式（UI.md
              // §2.3）。桌面（侧栏可见）不渲染——侧栏已标明当前页，标题只属
              // 窄屏（C6）。
              if (prism.ViewScope.isMobileOf(context)) ...[
                Text(
                  l10n.tabSort,
                  style: TextStyle(
                    fontFamily: EchoFonts.serif,
                    fontFamilyFallback: EchoFonts.serifFallback,
                    fontSize: 22,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                ),
                // 窄屏标题下间距与总结页「标题 → 分段控件」一致（副标题删除后
                // 原 4px 过紧，12px 对齐 summary_page）。
                const SizedBox(height: 12),
              ],
              // Tab 行：SegmentedControl（UI.md §4.4；标签带计数，段多/长时
              // 单行省略，textScaler 2.0 不溢出）。
              prism.SegmentedControl<String>(
                segments: [
                  ('pending', _tabLabel(l10n.sortTabPending, _countOf(pending))),
                  ('trash', _tabLabel(l10n.sortTabTrash, _countOf(trashed))),
                ],
                value: _tab == 0 ? 'pending' : 'trash',
                onChanged: (next) {
                  final tab = next == 'trash' ? 1 : 0;
                  EchoLog.info('界面', '归置页切换标签：${tab == 0 ? '待确认' : '最近删除'}');
                  setState(() => _tab = tab);
                },
              ),
              const SizedBox(height: 16),
              Expanded(
                child: _tab == 0 ? _PendingTab(clips: pending) : _TrashTab(clips: trashed),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Tab 标签：计数 > 0 时拼到标签后（原型 .tabs .tnum）。
  static String _tabLabel(String label, int count) => count > 0 ? '$label $count' : label;

  static int _countOf(AsyncValue<List<Recording>> clips) =>
      clips.maybeWhen(data: (l) => l.length, orElse: () => 0);
}

/// 待确认列表：行式列表（DecorationListItem 系）——标题 / 时间区间 /
/// 状态徽章；按压展开文字稿与判定按钮（是正事 / 不是正事 / 回放）。
final class _PendingTab extends StatelessWidget {
  const _PendingTab({required this.clips});

  final AsyncValue<List<Recording>> clips;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return clips.maybeWhen(
      loading: () => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: prism.ActivityIndicator(size: 24, semanticLabel: l10n.loading),
        ),
      ),
      orElse: () => const SizedBox.shrink(),
      data: (list) {
        if (list.isEmpty) {
          return _EmptyState(icon: LucideIcons.check, label: l10n.sortPendingEmpty);
        }
        return ListView(
          children: [
            prism.generateSection(items: [for (final r in list) _PendingRow(recording: r)]),
          ],
        );
      },
    );
  }
}

/// 待确认一行：标题 / 时间区间 / 状态徽章；按压展开文字稿、行内播放条与
/// 判定按钮（是正事 / 不是正事）。
final class _PendingRow extends ConsumerStatefulWidget {
  const _PendingRow({required this.recording});

  final Recording recording;

  @override
  ConsumerState<_PendingRow> createState() => _PendingRowState();
}

final class _PendingRowState extends ConsumerState<_PendingRow> {
  bool _expanded = false;

  // 行内就地播放（2026-10-23 用户走查：「不要打开新页面，就在这里播放」，
  // clip_card.dart:3-4 注释记录）：与 ClipCard 同套 AudioPlayback 模式——
  // 播放器懒建（第一次点播放才创建），组件销毁时拆除；收起只暂停（保留
  // 进度与已加载的播放器，再展开可原地续播）。
  AudioPlayback? _player;
  Future<void>? _loadFuture;
  bool _playing = false;
  Duration _position = Duration.zero;
  StreamSubscription<void>? _positionSub;
  StreamSubscription<void>? _playingSub;

  /// 互斥位 notifier 的引用缓存：dispose 里不能再用 ref（riverpod 3 禁止），
  /// 第一次播放时在挂载状态下取好，拆除时走这个字段。
  NowPlayingCardId? _playbackOwner;

  /// 本行播放被其他卡片抢占时自行暂停（同一时刻只有一处出声）。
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
      // seek 必须等 load 完成（just_audio 未装载不能定位）；缓存 load
      // Future，连点 / 拖动连发 seek 时共用同一次装载。
      _loadFuture = player.load(path);
    }
    await _loadFuture;
    _playbackOwner ??= ref.read(nowPlayingCardIdProvider.notifier);
    _playbackOwner!.claim(recording.id);
    await _player!.seek(at);
    await _player!.play();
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

  /// 三分类动作统一出口：记动作名，失败留一条 error（动作写回仓储，
  /// 界面靠流刷新）。
  Future<void> _runTriage(Future<void> Function() action, String label, String id) async {
    EchoLog.info('界面', '归置页$label（${echoShortId(id)}）');
    try {
      await action();
    } catch (error, stackTrace) {
      EchoLog.error('页面', '归置页$label失败（${echoShortId(id)}）', error, stackTrace);
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    final recording = widget.recording;
    final transcriptAsync = ref.watch(transcriptProvider(recording.id));
    // 其他卡片开始播放时本行让位（build 里监听，与组件生命周期同步）。
    ref.listen(nowPlayingCardIdProvider, (_, next) => _yieldPlayback(next));
    // 标题回退链与 ClipCard 一致：片段标题 → 文字稿首句 →（已完成 →
    // 附注或「暂无文字稿」/ 未完成 → 「处理中」）。
    final title =
        recording.title ??
        transcriptAsync.value?.utterances.firstOrNull?.text ??
        (recording.status == ProcessingStatus.completed
            ? (recording.triageNote ?? l10n.noTranscript)
            : l10n.statusProcessing);

    return Column(
      children: [
        prism.DecorationListItem(
          title: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: prism.AppTextStyle.body.of(context, emphasized: true),
          ),
          subtitle: _timeRange(context, recording, scheme),
          trailing: TriageBadge(status: recording.triage),
          onPressed: () {
            // 收起即暂停：播放条藏起来了，声音没理由继续（ClipCard 同语义）。
            if (_expanded) {
              _player?.pause();
            }
            EchoLog.debug('界面', '归置页待确认条目${_expanded ? '收起' : '展开'}（${echoShortId(recording.id)}）');
            setState(() => _expanded = !_expanded);
          },
        ),
        if (_expanded)
          Padding(
            padding: const EdgeInsets.fromLTRB(17, 4, 17, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 行内播放条（2026-10-23 用户走查：就地播放不跳页）：
                // 播放/暂停键 + 说话人进度带（点/拖跳转）+ 等宽进度数字，
                // 与 ClipCard 展开区同构；「回放」进详情页按钮已移除。
                Row(
                  children: [
                    prism.IconButton(
                      key: const Key('pending-play-toggle'),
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
                          '归置页行内播放${_playing ? '暂停' : '播放'}（${echoShortId(recording.id)}）',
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
                        utterances: transcriptAsync.value?.utterances ?? const [],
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
                const SizedBox(height: 12),
                _TranscriptLines(recording: recording, transcriptAsync: transcriptAsync),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    // 确认 = 青瓷语义显式色（UI.md §2.2a，不走 successContainer 库绿）。
                    prism.OutlinedButton.icon(
                      key: const Key('confirm-clip'),
                      onPressed: () => unawaited(
                        _runTriage(
                          () => ref.read(triageActionsProvider).confirm(recording.id),
                          '确认片段',
                          recording.id,
                        ),
                      ),
                      style: _jadeButtonStyle(
                        dark: prism.Theme.brightnessOf(context) == Brightness.dark,
                      ),
                      icon: const Icon(LucideIcons.check, size: 12),
                      label: Text(l10n.confirmClip),
                    ),
                    prism.OutlinedButton.icon(
                      key: const Key('reject-clip'),
                      onPressed: () => unawaited(
                        _runTriage(
                          () => ref.read(triageActionsProvider).reject(recording.id),
                          '判为非正事',
                          recording.id,
                        ),
                      ),
                      style: _dangerButtonStyle(
                        dark: prism.Theme.brightnessOf(context) == Brightness.dark,
                      ),
                      icon: const Icon(LucideIcons.trash2, size: 12),
                      label: Text(l10n.rejectClip),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// 最近删除列表：行式列表——信息行 + 行下到期倒计时（自绘危险色进度条）/
/// 首句预览 / 恢复 / 立即彻底删除 / 查看文字稿。
final class _TrashTab extends StatelessWidget {
  const _TrashTab({required this.clips});

  final AsyncValue<List<Recording>> clips;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return clips.maybeWhen(
      loading: () => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: prism.ActivityIndicator(size: 24, semanticLabel: l10n.loading),
        ),
      ),
      orElse: () => const SizedBox.shrink(),
      data: (list) {
        if (list.isEmpty) {
          return _EmptyState(icon: LucideIcons.trash2, label: l10n.sortTrashEmpty);
        }
        return ListView(
          children: [
            prism.generateSection(items: [for (final r in list) _TrashRow(recording: r)]),
          ],
        );
      },
    );
  }
}

/// 最近删除一行：信息行（标题 / 时间 / 状态徽章）+ 行下倒计时与操作区。
final class _TrashRow extends ConsumerStatefulWidget {
  const _TrashRow({required this.recording});

  final Recording recording;

  @override
  ConsumerState<_TrashRow> createState() => _TrashRowState();
}

final class _TrashRowState extends ConsumerState<_TrashRow> {
  bool _showTranscript = false;

  /// 彻底删除不可恢复：先确认再删（环 10 起 Prism 弹窗）。危险确认按钮
  /// style 传**明暗配对** dangerInk/danger 显式色（UI.md §2.2a：亮色浅底用
  /// dangerInk 0xFF945151，暗底用 danger 0xFFB58585；不用 destructive 库红）。
  Future<void> _confirmPurge(BuildContext context, String recordingId) async {
    final l10n = AppLocalizations.of(context)!;
    EchoLog.info('界面', '归置页请求彻底删除（${echoShortId(recordingId)}）');
    final dangerFg = prism.Theme.brightnessOf(context) == Brightness.dark
        ? EchoColors.danger
        : EchoColors.dangerInk;
    final ok = await prism.showFloatingDialog<bool>(
      context: context,
      child: prism.AlertDialog(
        title: l10n.purgeConfirmTitle,
        actions: [
          prism.TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          prism.TextButton(
            key: const Key('confirm-purge'),
            onPressed: () => Navigator.of(context).pop(true),
            style: prism.ButtonStyle.from(foregroundColor: dangerFg),
            child: Text(l10n.deleteClipNow),
          ),
        ],
        child: Text(l10n.purgeConfirmBody),
      ),
    );
    if (ok == true) {
      EchoLog.info('界面', '归置页确认彻底删除（${echoShortId(recordingId)}）');
      try {
        await ref.read(triageActionsProvider).deleteNow(recordingId);
      } catch (error, stackTrace) {
        EchoLog.error('页面', '彻底删除片段失败（${echoShortId(recordingId)}）', error, stackTrace);
        rethrow;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    final dark = prism.Theme.brightnessOf(context) == Brightness.dark;
    final recording = widget.recording;
    final schedule = recording.trashSchedule;
    final daysLeft = schedule?.daysLeft ?? 0;
    final fraction = schedule?.fractionLeft ?? 0;
    final transcriptAsync = ref.watch(transcriptProvider(recording.id));
    final peek = transcriptAsync.maybeWhen(
      data: (t) => t?.utterances.firstOrNull?.text,
      orElse: () => null,
    );
    final dangerFg = dark ? EchoColors.danger : EchoColors.dangerInk;

    return Column(
      children: [
        prism.DecorationListItem(
          title: Text(
            recording.title ?? l10n.statusTrashed,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: prism.AppTextStyle.body.of(context, emphasized: true),
          ),
          subtitle: _timeRange(context, recording, scheme),
          trailing: TriageBadge(status: recording.triage),
          onPressed: () => setState(() => _showTranscript = !_showTranscript),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(17, 0, 17, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 到期倒计时进度条（原型 .trash-meter：3px 高、剩余比例）。
              // 自绘危险色（UI.md §2.2a——prism.LinearProgressIndicator 填充
              // 固定主题主色，危险语义必须显式传色，不落库主色）。
              SizedBox(
                width: 220,
                height: 3,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: ColoredBox(
                    color: scheme.outlineVariant,
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: fraction.clamp(0.02, 1.0),
                      child: ColoredBox(color: dangerFg),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.daysLeftToPurge(daysLeft),
                style: prism.AppTextStyle.caption2.of(context).copyWith(color: dangerFg),
              ),
              if (peek != null) ...[
                const SizedBox(height: 6),
                Text(
                  peek,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: prism.AppTextStyle.caption1
                      .of(context)
                      .copyWith(color: scheme.onSurfaceVariant),
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  prism.OutlinedButton.icon(
                    key: const Key('recover-clip'),
                    onPressed: () {
                      EchoLog.info('界面', '归置页恢复片段（${echoShortId(recording.id)}）');
                      unawaited(
                        ref.read(triageActionsProvider).recover(recording.id).catchError((
                          Object error,
                          StackTrace stackTrace,
                        ) {
                          EchoLog.error(
                            '页面',
                            '恢复片段失败（${echoShortId(recording.id)}）',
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
                    key: const Key('purge-clip'),
                    onPressed: () => _confirmPurge(context, recording.id),
                    style: _dangerButtonStyle(dark: dark),
                    icon: const Icon(LucideIcons.x, size: 12),
                    label: Text(l10n.deleteClipNow),
                  ),
                  prism.TextButton(
                    onPressed: () {
                      EchoLog.debug(
                        '界面',
                        '归置页${_showTranscript ? '隐藏' : '查看'}文字稿（${echoShortId(recording.id)}）',
                      );
                      setState(() => _showTranscript = !_showTranscript);
                    },
                    child: Text(_showTranscript ? l10n.hideTranscript : l10n.viewTranscript),
                  ),
                ],
              ),
              if (_showTranscript) ...[
                const SizedBox(height: 4),
                _TranscriptLines(recording: recording, transcriptAsync: transcriptAsync),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// 时间区间副标题（等宽 + tabular，UI.md §2.3 页面级显式样式）。
Widget _timeRange(BuildContext context, Recording recording, prism.ColorScheme scheme) => Text(
  '${formatClock(recording.startedAt)} – ${formatClock(recording.endedAt)}',
  maxLines: 1,
  overflow: TextOverflow.ellipsis,
  style: prism.AppTextStyle.caption2
      .of(context)
      .copyWith(
        color: scheme.onSurfaceVariant,
        fontFamily: EchoFonts.mono,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
);

/// 文字稿说话人行（与 ClipCard 的展开行同构：等宽时间戳 + 说话人标签 +
/// 文本）。加载中转圈，暂无稿时给说明。
final class _TranscriptLines extends StatelessWidget {
  const _TranscriptLines({required this.recording, required this.transcriptAsync});

  final Recording recording;
  final AsyncValue<Transcript?> transcriptAsync;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    return transcriptAsync.maybeWhen(
      loading: () => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: prism.ActivityIndicator(size: 14, semanticLabel: l10n.loading),
      ),
      orElse: () => const SizedBox.shrink(),
      data: (t) {
        if (t == null || t.utterances.isEmpty) {
          return Text(
            l10n.noTranscript,
            style: prism.AppTextStyle.caption1.of(context).copyWith(color: scheme.onSurfaceVariant),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final line in t.utterances)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formatClock(recording.startedAt.add(line.start)),
                      style: prism.AppTextStyle.caption2
                          .of(context)
                          .copyWith(
                            color: scheme.onSurfaceVariant,
                            fontFamily: EchoFonts.mono,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                    ),
                    const SizedBox(width: 10),
                    if (line.speaker != null) ...[
                      Container(
                        margin: const EdgeInsets.only(top: 3),
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          l10n.speakerLabel(line.speaker!),
                          style: prism.AppTextStyle.caption2
                              .of(context)
                              .copyWith(color: speakerPaletteColor(line.speaker!), fontSize: 10.5),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: Text(
                        line.text,
                        style: prism.AppTextStyle.caption1.of(context).copyWith(height: 1.6),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// 空列表占位（原型 .empty：glyph + 说明）。
final class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = prism.ColorScheme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 44),
        child: Column(
          children: [
            Icon(icon, size: 26, color: scheme.outline),
            const SizedBox(height: 12),
            Text(
              label,
              style: prism.AppTextStyle.body.of(context).copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

/// 确认类按钮样式：青瓷语义显式色（UI.md §2.2a）。
prism.ButtonStyle _jadeButtonStyle({required bool dark}) {
  final color = dark ? EchoColors.jade : EchoColors.jadeDeep;
  return prism.ButtonStyle(
    foregroundColor: WidgetStateProperty<Color?>.fromMap({
      WidgetState.disabled: color.withValues(alpha: 0.38),
      WidgetState.any: color,
    }),
    side: WidgetStateProperty<BorderSide?>.fromMap({
      WidgetState.disabled: BorderSide(color: color.withValues(alpha: 0.2)),
      WidgetState.any: BorderSide(color: color),
    }),
  );
}

/// 危险动作按钮样式：明暗配对 dangerInk/danger 前景 + **同分支**半透明描边
/// （UI.md §2.2a——亮色下描边不再是无条件暗档色导致近乎不可见；环 10 换
/// Prism 弹窗的危险按钮沿用此口径，不用 destructive）。
prism.ButtonStyle _dangerButtonStyle({required bool dark}) {
  final fg = dark ? EchoColors.danger : EchoColors.dangerInk;
  return prism.ButtonStyle(
    foregroundColor: WidgetStateProperty<Color?>.fromMap({
      WidgetState.disabled: fg.withValues(alpha: 0.38),
      WidgetState.any: fg,
    }),
    side: WidgetStateProperty<BorderSide?>.fromMap({
      WidgetState.disabled: BorderSide(color: fg.withValues(alpha: 0.2)),
      WidgetState.any: BorderSide(color: fg.withValues(alpha: 0.45)),
    }),
  );
}
