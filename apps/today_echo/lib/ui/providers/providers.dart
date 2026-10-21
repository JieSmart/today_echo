/// Riverpod provider 清单：echo_core 每个界面用到的契约一个 Provider，
/// 默认 `throw UnimplementedError`，由装配层（或 demo）override；
/// 另外提供由契约派生的界面状态 provider。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart' hide Notifier;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../playback/audio_playback.dart';

// ---------------------------------------------------------------------------
// 契约 provider：装配层需要 override 的清单。
// ---------------------------------------------------------------------------

/// 自动录音的开关与状态。
final recorderControllerProvider = Provider<RecorderController>(
  (ref) => throw UnimplementedError('装配层须 override recorderControllerProvider'),
);

/// 后处理（降噪 → 转写 → 说话人分离）的进度。
final pipelineControllerProvider = Provider<PipelineController>(
  (ref) => throw UnimplementedError('装配层须 override pipelineControllerProvider'),
);

/// 手动触发生成每日总结。
final summaryControllerProvider = Provider<SummaryController>(
  (ref) => throw UnimplementedError('装配层须 override summaryControllerProvider'),
);

final recordingRepositoryProvider = Provider<RecordingRepository>(
  (ref) => throw UnimplementedError('装配层须 override recordingRepositoryProvider'),
);

final transcriptRepositoryProvider = Provider<TranscriptRepository>(
  (ref) => throw UnimplementedError('装配层须 override transcriptRepositoryProvider'),
);

final summaryRepositoryProvider = Provider<SummaryRepository>(
  (ref) => throw UnimplementedError('装配层须 override summaryRepositoryProvider'),
);

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => throw UnimplementedError('装配层须 override settingsRepositoryProvider'),
);

final secretStoreProvider = Provider<SecretStore>(
  (ref) => throw UnimplementedError('装配层须 override secretStoreProvider'),
);

final modelManagerProvider = Provider<ModelManager>(
  (ref) => throw UnimplementedError('装配层须 override modelManagerProvider'),
);

/// 权限申请回调，由装配层实现（真正弹系统对话框）。
abstract interface class PermissionGateway {
  Future<bool> requestMicrophone();

  Future<bool> requestNotifications();
}

final permissionGatewayProvider = Provider<PermissionGateway>(
  (ref) => throw UnimplementedError('装配层须 override permissionGatewayProvider'),
);

/// 播放器工厂：每个片段详情页调用一次创建独立实例（just_audio 实现）。
final audioPlaybackFactoryProvider = Provider<AudioPlaybackFactory>(
  (ref) => throw UnimplementedError('装配层须 override audioPlaybackFactoryProvider'),
);

// ---------------------------------------------------------------------------
// 派生状态 provider。
// ---------------------------------------------------------------------------

/// 录音状态流。
final recorderStatusProvider = StreamProvider<RecorderStatus>(
  (ref) => ref.watch(recorderControllerProvider).status,
);

/// 输入音频的实时电平流（画「正在收音」的波形）。
///
/// 控制器的电平流是稳定的 broadcast 流（引擎重建时由控制器内部转发），
/// 组件在 initState 里读一次订阅即可，不需要按值响应。
final recorderLevelStreamProvider = Provider<Stream<double>>(
  (ref) => ref.watch(recorderControllerProvider).levels,
);

/// 录制中的实时转写行（LiveClip 的 TLine 流）。
final liveTranscriptProvider = StreamProvider<List<LiveUtterance>>(
  (ref) => ref.watch(recorderControllerProvider).liveTranscript,
);

/// 后处理进度流。
final pipelineProgressProvider = StreamProvider<PipelineProgress>(
  (ref) => ref.watch(pipelineControllerProvider).progress,
);

/// 用户设置：先取一次当前值，再叠加设置变化流。
final settingsProvider = StreamProvider<AppSettings>((ref) async* {
  final repo = ref.watch(settingsRepositoryProvider);
  yield await repo.load();
  yield* repo.watch();
});

/// 界面上「当前查看的那一天」（本地时区自然日）。
final class SelectedDay extends Notifier<DateTime> {
  @override
  DateTime build() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  /// 切换查看的日期。
  void set(DateTime day) => state = DateTime(day.year, day.month, day.day);

  /// 前进 / 回退若干天。
  void shift(int days) => set(state.add(Duration(days: days)));

  /// 跨午夜：如果用户正看着「昨天」，自动切到新的一天（手动翻看更早的
  /// 历史日期时不动，避免把正在看的内容抢走）。
  void rollToTodayIfFollowing({DateTime? now}) {
    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    final yesterday = today.subtract(const Duration(days: 1));
    if (state == yesterday || state.isAfter(today)) {
      state = today;
    }
  }
}

final selectedDayProvider = NotifierProvider<SelectedDay, DateTime>(SelectedDay.new);

/// 某一天的片段列表（升序，来自 repository 的变化流）。
final recordingsOfDayProvider = StreamProvider.autoDispose.family<List<Recording>, DateTime>((
  ref,
  day,
) {
  return ref.watch(recordingRepositoryProvider).watchDay(day);
});

/// 某个片段的文字稿。
final transcriptProvider = FutureProvider.autoDispose.family<Transcript?, String>((
  ref,
  recordingId,
) {
  return ref.watch(transcriptRepositoryProvider).byRecording(recordingId);
});

/// 某一天的总结（可为 null，表示还没有）。
final summaryOfDayProvider = StreamProvider.autoDispose.family<DailySummary?, DateTime>((ref, day) {
  return ref.watch(summaryRepositoryProvider).watchDay(day);
});

/// 某月「有片段」的日期集合（日历打点用）。
///
/// [monthKey] = year * 100 + month。一次 all() 折叠出当月集合——契约层
/// 没有 watchAll，翻月时 autoDispose 会重新拉；若日历常开翻月频繁，
/// 升级路径是给 RecordingRepository 加按月 watch（见 calendar_panel 取舍注释）。
/// 最近删除的片段也算「有数据」：日历回答的是「这一天有没有录过」，
/// 而不是「现在还剩什么」。
final recordedDaysProvider = FutureProvider.autoDispose.family<Set<DateTime>, int>((
  ref,
  monthKey,
) async {
  final recordings = await ref.watch(recordingRepositoryProvider).all();
  final year = monthKey ~/ 100;
  final month = monthKey % 100;
  return {
    for (final recording in recordings)
      if (recording.startedAt.year == year && recording.startedAt.month == month)
        DateTime(recording.startedAt.year, recording.startedAt.month, recording.startedAt.day),
  };
});

// ---------------------------------------------------------------------------
// 三分类（归置）provider。
// ---------------------------------------------------------------------------

/// 片段列表按开始时间降序（最新在前）。
///
/// 「归置」页的待确认 / 最近删除用这个顺序：积压几十段时第一眼该看到
/// 最新的，而不是最旧的噪音片段常年霸首。注意总结参与清单
/// （confirmedClipsProvider）必须保持时间正序（总结文字稿按片段顺序
/// 拼接），不要共用这个排序。
List<Recording> _newestFirst(List<Recording> recordings) =>
    [...recordings]..sort((a, b) => b.startedAt.compareTo(a.startedAt));

/// 「待确认」片段列表（按开始时间降序：最新在前）。
final pendingClipsProvider = StreamProvider.autoDispose<List<Recording>>((ref) {
  return ref
      .watch(recordingRepositoryProvider)
      .watchTriage({TriageStatus.pending})
      .map(_newestFirst);
});

/// 「最近删除」片段列表（按开始时间降序：最新在前）。
final trashedClipsProvider = StreamProvider.autoDispose<List<Recording>>((ref) {
  return ref
      .watch(recordingRepositoryProvider)
      .watchTriage({TriageStatus.rejected})
      .map(_newestFirst);
});

/// 「已确认正事」片段列表（总结页参与清单）。
final confirmedClipsProvider = StreamProvider.autoDispose<List<Recording>>((ref) {
  return ref.watch(recordingRepositoryProvider).watchTriage({TriageStatus.confirmed});
});

/// 已确认段数（导航徽标 / 今日页副标题）。
final confirmedCountProvider = StreamProvider.autoDispose<int>((ref) {
  return ref
      .watch(recordingRepositoryProvider)
      .watchTriage({TriageStatus.confirmed})
      .map((list) => list.length);
});

/// 某一天「已确认正事」的片段数（今日页按钮与副标题只算当天）。
final confirmedCountOfDayProvider = StreamProvider.autoDispose.family<int, DateTime>((ref, day) {
  final date = DateTime(day.year, day.month, day.day);
  return ref
      .watch(recordingRepositoryProvider)
      .watchDay(date)
      .map((list) => list.where((r) => r.triage == TriageStatus.confirmed).length);
});

/// 某一天「待确认」的片段数（只算当天）。
final pendingCountOfDayProvider = StreamProvider.autoDispose.family<int, DateTime>((ref, day) {
  final date = DateTime(day.year, day.month, day.day);
  return ref
      .watch(recordingRepositoryProvider)
      .watchDay(date)
      .map((list) => list.where((r) => r.triage == TriageStatus.pending).length);
});

/// 大模型 API Key 是否已配置（无 Key 时判定与总结都无法调用模型）。
final llmKeyConfiguredProvider = FutureProvider<bool>((ref) async {
  final value = await ref.watch(secretStoreProvider).read(SecretKeys.llmApiKey);
  return value != null && value.isNotEmpty;
});

/// 待确认段数（侧栏/底栏「归置」徽标）。
final pendingCountProvider = StreamProvider.autoDispose<int>((ref) {
  return ref
      .watch(recordingRepositoryProvider)
      .watchTriage({TriageStatus.pending})
      .map((list) => list.length);
});

/// 三分类用户动作：确认正事 / 判不是正事 / 反悔（改回待确认）/ 恢复 / 立即彻底删除。
///
/// 状态迁移直接写回 RecordingRepository（UI 流会自动刷新）；
/// 最近删除的保留天数从当前设置读取。
abstract interface class TriageActions {
  /// 待确认 → 已确认（正事，参与总结）。
  Future<void> confirm(String recordingId);

  /// 待确认 / 已确认 → 最近删除（记录 trashedAt 与保留天数）。
  Future<void> reject(String recordingId);

  /// 已确认 → 待确认（反悔）。
  Future<void> unconfirm(String recordingId);

  /// 最近删除 → 待确认（恢复）。
  Future<void> recover(String recordingId);

  /// 最近删除 → 连文字带音频立即彻底删除。
  Future<void> deleteNow(String recordingId);

  /// 自动重试已暂停的片段：清掉失败附注，让下一次后处理重新判定。
  Future<void> retryTriage(String recordingId);
}

final triageActionsProvider = Provider<TriageActions>(
  (ref) => throw UnimplementedError('装配层须 override triageActionsProvider'),
);

/// 重新判定所有「已完成但未定论」的片段（自动重试暂停后由用户手动触发）。
///
/// 与后处理流水线分开：`PipelineController.runNow()` 只处理未完成的片段，
/// 不会触发三分类判定（判定是编排器的后续步骤）。装配层接入
/// `SegmentTriageRunner.processCompleted`；演示/测试默认空操作。
final triageReprocessProvider = Provider<Future<void> Function()>((ref) => () async {});

/// 模型是否全部就绪。
final modelReadyProvider = FutureProvider<bool>((ref) {
  return ref.watch(modelManagerProvider).isReady();
});

/// 实时字幕模型（流式识别，三档共用）是否就绪；false 时录制没有实时字幕。
final liveAsrReadyProvider = FutureProvider<bool>((ref) {
  return ref.watch(modelManagerProvider).liveAsrReady();
});

/// 全文检索的一条结果：命中句子 + 所属片段（用于显示日期时间、跳转定位）。
final class SearchEntry {
  const SearchEntry({required this.hit, this.recording});

  final TranscriptHit hit;

  /// 命中所在的片段；已被删除时为 null。
  final Recording? recording;

  /// 展示用的时间：优先片段开始时间。
  DateTime? get displayedAt => recording?.startedAt;
}

/// 执行一次全文检索，并补齐每条命中的片段信息。
final searchResultsProvider = FutureProvider.autoDispose.family<List<SearchEntry>, String>((
  ref,
  query,
) async {
  final repo = ref.watch(transcriptRepositoryProvider);
  final recordingRepo = ref.watch(recordingRepositoryProvider);
  final hits = await repo.search(query);
  final entries = <SearchEntry>[];
  for (final hit in hits) {
    final recording = await recordingRepo.byId(hit.recordingId);
    entries.add(SearchEntry(hit: hit, recording: recording));
  }
  return entries;
});
