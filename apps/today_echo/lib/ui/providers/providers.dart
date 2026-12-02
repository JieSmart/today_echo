/// Riverpod provider 清单：echo_core 每个界面用到的契约一个 Provider，
/// 默认 `throw UnimplementedError`，由装配层（或 demo）override；
/// 另外提供由契约派生的界面状态 provider。
library;

import 'dart:async';

import 'package:echo_audio/echo_audio.dart';
import 'package:echo_core/echo_core.dart' hide Notifier;
import 'package:echo_data/echo_data.dart';
import 'package:echo_update/echo_update.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:record/record.dart' show InputDevice;

import '../../platform/update_installer.dart';
import '../../services/app_local_state.dart';
import '../../services/app_version.dart';
import '../../services/crash_report/crash_archive.dart';
import '../../services/crash_report/crash_report_service.dart';
import '../../services/crash_report/external_url_opener.dart';
import '../../services/crash_report/github_crash_issue_client.dart';
import '../../services/storage_location_service.dart';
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

/// 手动触发生成「本周回响」周总结（与日总结并列，独立装配）。
/// 函数形态便于 demo/测试注入轻量实现，不绑定具体服务类。
final weeklySummaryGenerateProvider = Provider<Future<WeeklySummary> Function(DateTime weekStart)>(
  (ref) => throw UnimplementedError('装配层须 override weeklySummaryGenerateProvider'),
);

/// 每周总结仓储（UI 观察某周已有周总结）。
final weeklySummaryRepositoryProvider = Provider<WeeklySummaryRepository>(
  (ref) => throw UnimplementedError('装配层须 override weeklySummaryRepositoryProvider'),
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

/// 当前正在卡内播放音频的片段 id（null = 没有卡在播）。
///
/// 卡片播放是就地、单实例语义：某张卡开始播时写入自己 id，其余卡监听到
/// id 易主即自行暂停——同一时刻只有一张卡出声。
final class NowPlayingCardId extends Notifier<String?> {
  @override
  String? build() => null;

  /// 某张卡开始播放（写入自己 id，其余卡监听到易主即让位）。
  void claim(String recordingId) => state = recordingId;

  /// 播放结束 / 卡片销毁时清位（仍是自己持有才清，不误伤新主人）。
  void releaseIf(String recordingId) {
    if (state == recordingId) {
      state = null;
    }
  }
}

final nowPlayingCardIdProvider = NotifierProvider<NowPlayingCardId, String?>(NowPlayingCardId.new);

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

/// 本地状态（监听标记、更新说明已见版本等）：装配层 override 为
/// [AppLocalState]；默认 throw，避免测试悄悄绕过真实存储。
final appLocalStateProvider = Provider<AppLocalState>(
  (ref) => throw UnimplementedError('装配层须 override appLocalStateProvider'),
);

/// 启动期崩溃提示是否正在检查/展示。
///
/// 崩溃提示优先：`CrashReportPromptHost` 在检查与弹窗期间置 true，更新
/// 说明弹窗监听它，等崩溃提示结束后再检查，保证两者不会同时出现。
final class CrashPromptActive extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool value) => state = value;
}

final crashPromptActiveProvider = NotifierProvider<CrashPromptActive, bool>(CrashPromptActive.new);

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

/// 某周「本周回响」的周总结（weekStart 归一到周一，仓储内部也归一）。
final weeklySummaryOfProvider = StreamProvider.autoDispose.family<WeeklySummary?, DateTime>((
  ref,
  weekStart,
) {
  return ref.watch(weeklySummaryRepositoryProvider).watchWeekStart(weekStart);
});

/// 某月「有片段」的日期集合（日历打点用）。
///
/// [monthKey] = year * 100 + month。数据层按月 SQL 聚合（只取该月去重的
/// 开始时刻，不拉全表，BACKLOG A2-7），翻月时 autoDispose 重新拉。
/// 最近删除的片段也算「有数据」：日历回答的是「这一天有没有录过」，
/// 而不是「现在还剩什么」。
final recordedDaysProvider = FutureProvider.autoDispose.family<Set<DateTime>, int>((
  ref,
  monthKey,
) async {
  final year = monthKey ~/ 100;
  final month = monthKey % 100;
  return ref.watch(recordingRepositoryProvider).recordedDaysOfMonth(year, month);
});

/// 当前「连续记录天数」（今日页头部行显示）。
///
/// 数据源同日历打点（recordedDaysOfMonth 按月聚合，跨月并批在
/// computeRecordingStreak 里做）；「今天有录音」不必实时——片段落库
/// 时间轴流刷新，这里在页面可见期间按天失效即可（autoDispose + 当天
/// key，跨午夜翻新）。N=0 由 UI 决定低调处理。
final streakDaysProvider = FutureProvider.autoDispose.family<int, DateTime>((ref, today) {
  return computeRecordingStreak(ref.watch(recordingRepositoryProvider), today);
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

/// LLM 供应商域配置仓储（`config/llm.json`）：装配层 override，UI 供应商
/// 管理页与「已配置」判定共用。
final llmConfigRepositoryProvider = Provider<LlmConfigRepository>(
  (ref) => throw UnimplementedError('装配层须 override llmConfigRepositoryProvider'),
);

/// LLM 客户端动作（测试连接 / 拉取模型）：装配层 override 为 echo_summary
/// 的 [LlmModelCatalog]；demo/测试注入 fake。null = UI 用默认实现。
final llmClientActionsProvider = Provider<({ConnectionTester tester, ModelListFetcher fetcher})?>(
  (ref) => null,
);

/// 大模型是否已可用（总结页引导卡）：指派的总结供应商存在、启用，且
/// baseUrl / apiKey / 模型齐备。
///
/// 基于 repo.watch() 的流：设置里即配即消——保存配置后引导卡立即消失，
/// 不需要重开页面（旧 FutureProvider 只在首次读时取值，保存后不刷新）。
///
/// 无配置时判定与总结都无法调用模型；判定只看「总结指派」，判定链路
/// 与总结共用同一供应商（未单独指派判定模型时由 UI 任务后续补充口径）。
final llmConfiguredProvider = StreamProvider<bool>((ref) {
  return ref.watch(llmConfigRepositoryProvider).watch().map(_isConfigured);
});

/// 「配置齐备」判定纯函数（口径见 [llmConfiguredProvider]）。
bool _isConfigured(LlmConfigFile file) {
  final provider = file.providerById(file.assignments.summaryProviderId);
  if (provider == null || !provider.enabled) {
    return false;
  }
  if (provider.baseUrl.trim().isEmpty || provider.apiKey.trim().isEmpty) {
    return false;
  }
  return file.assignments.summaryModelId.isNotEmpty &&
      provider.models.any((m) => m.id == file.assignments.summaryModelId);
}

/// 旧名过渡别名：语义已升级为「供应商域配置齐备」，见 [llmConfiguredProvider]。
@Deprecated('改用 llmConfiguredProvider（语义已从「有 API Key」升级为「供应商域配置齐备」）')
final llmKeyConfiguredProvider = llmConfiguredProvider;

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

// ---------------------------------------------------------------------------
// 单片段重转写 provider。
// ---------------------------------------------------------------------------

/// 单片段重转写的底层动作：装配层 override 为 `PostProcessor.retranscribe`
///（用当前模型档位/远程 ASR 设置重跑转写+分离并覆盖文字稿，失败保留旧稿）。
final retranscribeProvider = Provider<Future<void> Function(String recordingId)>(
  (ref) => throw UnimplementedError('装配层须 override retranscribeProvider'),
);

/// 重转写失败的用户可读异常：message 是纯中文句子，卡片直接展示
///（底层 StateError 的 `Bad state: ` 前缀在这里被剥掉）。
final class RetranscribeException implements Exception {
  const RetranscribeException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 面向 UI 的重转写动作：调用 [retranscribeProvider] 并在成功后刷新该片段的
/// 文字稿缓存（否则卡片仍显示旧转写）；失败把异常转成 [RetranscribeException]
///（message 为纯中文句子）再抛，由每卡状态接管展示。
final retranscribeClipProvider = Provider<Future<void> Function(String recordingId)>((ref) {
  return (recordingId) async {
    try {
      await ref.read(retranscribeProvider)(recordingId);
    } catch (error) {
      throw RetranscribeException(error is StateError ? error.message : '$error');
    }
    ref.invalidate(transcriptProvider(recordingId));
  };
});

/// 单张卡片的重转写状态：running（按钮禁用转圈）与 error（卡片内红字）。
final class ClipRetranscribeState {
  const ClipRetranscribeState({required this.running, this.error});

  final bool running;
  final String? error;
}

/// 每张卡片的重转写状态表：只存活跃条目——成功即移除（回到无状态），
/// 失败保留 error 文案直到用户重试（start 覆盖旧错误）。
final class ClipRetranscribeStates extends Notifier<Map<String, ClipRetranscribeState>> {
  @override
  Map<String, ClipRetranscribeState> build() => const {};

  /// 某卡开始重转写（覆盖同 id 的旧错误）。
  void start(String recordingId) =>
      state = {...state, recordingId: const ClipRetranscribeState(running: true)};

  /// 某卡重转写成功：清掉条目（无 running 也无 error）。
  void succeed(String recordingId) {
    final next = {...state}..remove(recordingId);
    state = next;
  }

  /// 某卡重转写失败：按钮恢复可点，错误文案展示在卡片上。
  void fail(String recordingId, String message) =>
      state = {...state, recordingId: ClipRetranscribeState(running: false, error: message)};
}

final clipRetranscribeStateProvider =
    NotifierProvider<ClipRetranscribeStates, Map<String, ClipRetranscribeState>>(
      ClipRetranscribeStates.new,
    );

/// 数据存储位置服务：校验 / 迁移 / 写指针（设置页「数据存储路径」行）。
final storageLocationServiceProvider = Provider<StorageLocationService>(
  (ref) => throw UnimplementedError('装配层须 override storageLocationServiceProvider'),
);

/// 版本检查（GitHub Releases 公开列表）。
final updateCheckerProvider = Provider<UpdateChecker>(
  (ref) => throw UnimplementedError('装配层须 override updateCheckerProvider'),
);

/// 安装包流式下载器。
final updateDownloaderProvider = Provider<UpdateDownloader>(
  (ref) => throw UnimplementedError('装配层须 override updateDownloaderProvider'),
);

/// 安装包安装器（Android 系统安装器 / macOS 打开 dmg）。
final updateInstallerProvider = Provider<UpdateInstaller>(
  (ref) => throw UnimplementedError('装配层须 override updateInstallerProvider'),
);

/// 当前应用版本与平台信息（装配层从 package_info_plus / device_info_plus 读取）。
final appVersionProvider = Provider<AppVersionInfo>(
  (ref) => throw UnimplementedError('装配层须 override appVersionProvider'),
);

/// 崩溃报告存储（文件实现由装配层注入；测试用 fake）。
final crashReportStoreProvider = Provider<CrashReportStore>(
  (ref) => throw UnimplementedError('装配层须 override crashReportStoreProvider'),
);

/// `config/report.json` 配置仓储（崩溃上报 token）。
final crashReportConfigRepositoryProvider = Provider<ReportConfigRepository>(
  (ref) => throw UnimplementedError('装配层须 override crashReportConfigRepositoryProvider'),
);

/// GitHub issue 创建客户端（有 token 时自动上报）。
final crashIssueClientProvider = Provider<CrashIssueClient>(
  (ref) => throw UnimplementedError('装配层须 override crashIssueClientProvider'),
);

/// 系统浏览器打开链接（关于页 / 手动提交页）。
final externalUrlOpenerProvider = Provider<ExternalUrlOpener>(
  (ref) => throw UnimplementedError('装配层须 override externalUrlOpenerProvider'),
);

/// 枚举系统输入设备（设置页麦克风行用；测试可 override 成 fake）。
typedef InputDeviceLister = Future<List<InputDevice>> Function();

final inputDeviceListerProvider = Provider<InputDeviceLister>((ref) {
  return () async {
    final source = MicFrameSource();
    try {
      return await source.listInputDevices();
    } finally {
      await source.dispose();
    }
  };
});

/// 崩溃诊断包生成器（装配层按数据根注入）。
final crashArchiveBuilderProvider = Provider<CrashArchiveBuilder>(
  (ref) => throw UnimplementedError('装配层须 override crashArchiveBuilderProvider'),
);

/// 崩溃上报动作（打包 zip；有 token 上传并建 issue，否则降级本地 zip）。
final crashReportSubmitterProvider = Provider<CrashReportSubmitter>(
  (ref) => CrashReportService(
    loadConfig: ref.watch(crashReportConfigRepositoryProvider).load,
    client: ref.watch(crashIssueClientProvider),
    opener: ref.watch(externalUrlOpenerProvider),
    archiveBuilder: ref.watch(crashArchiveBuilderProvider),
  ),
);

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
