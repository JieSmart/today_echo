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

/// 模型是否全部就绪。
final modelReadyProvider = FutureProvider<bool>((ref) {
  return ref.watch(modelManagerProvider).isReady();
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

/// 模型下载进度（进行中时非 null）。
final modelDownloadProvider = FutureProvider.autoDispose<ModelDownloadProgress?>((ref) {
  final manager = ref.watch(modelManagerProvider);
  final completer = Completer<ModelDownloadProgress?>();
  late final StreamSubscription<ModelDownloadProgress> sub;
  sub = manager.ensureAll().listen(
    (progress) {
      if (!completer.isCompleted) {
        completer.complete(progress);
      }
    },
    onDone: () {
      if (!completer.isCompleted) {
        completer.complete(null);
      }
    },
    onError: (Object error) {
      if (!completer.isCompleted) {
        completer.completeError(error);
      }
    },
    cancelOnError: true,
  );
  ref.onDispose(() => unawaited(sub.cancel()));
  return completer.future;
});
