/// 本地持久化的契约：录音片段、文字稿、每日总结、设置。实现在 echo_data（drift + SQLite）。
library;

import '../models/app_settings.dart';
import '../models/daily_summary.dart';
import '../models/recording.dart';
import '../models/transcript.dart';
import '../models/triage.dart';
import '../models/weekly_summary.dart';
export '../models/triage.dart';
export '../models/weekly_summary.dart';

abstract interface class RecordingRepository {
  Future<void> upsert(Recording recording);
  Future<Recording?> byId(String id);

  /// 某一天（本地时区）开始的所有片段，按开始时间升序。
  Future<List<Recording>> byDay(DateTime day);

  /// 还没处理完的片段（recorded / denoised / failed），按开始时间升序。
  Future<List<Recording>> pending();

  /// 全部片段，按开始时间升序（供保留策略清理使用）。
  Future<List<Recording>> all();

  /// 某月（本地时区 [year] 年 [month] 月）有录音的日期集合（日历打点用）。
  ///
  /// 只看 startedAt，不分三分类状态与处理状态：最近删除的片段也算
  /// 「这一天录过」。数据层按月聚合（不拉全表），返回自然日（去掉时分秒）。
  Future<Set<DateTime>> recordedDaysOfMonth(int year, int month);

  /// 处于某几个三分类归置状态的片段，按开始时间升序
  /// （「归置」页的待确认 / 最近删除列表）。
  Future<List<Recording>> byTriage(Set<TriageStatus> statuses);

  /// 「最近删除」中已到期的片段（供到期清理）。
  Future<List<Recording>> expiredTrash();

  /// 监听某一天的片段列表变化（供界面时间轴使用）。
  Stream<List<Recording>> watchDay(DateTime day);

  /// 监听处于某几个三分类归置状态的片段变化（供「归置」页）。
  Stream<List<Recording>> watchTriage(Set<TriageStatus> statuses);

  Future<void> delete(String id);
}

/// 全文检索命中的一句话。
final class TranscriptHit {
  const TranscriptHit({required this.recordingId, required this.utterance});

  final String recordingId;
  final Utterance utterance;
}

abstract interface class TranscriptRepository {
  /// 保存（覆盖）某片段的文字稿。
  Future<void> save(Transcript transcript);
  Future<Transcript?> byRecording(String recordingId);

  /// 中文全文检索（不少于 1 个字符），按时间倒序。
  ///
  /// - [limit] / [offset] 分页取命中句（默认一页 50 条），供搜索页
  ///   「加载更多」增量拉取，不再一刀切截断；
  /// - [includeTrashed] 是否包含「最近删除」的片段（默认不含）。
  Future<List<TranscriptHit>> search(
    String query, {
    int limit = 50,
    int offset = 0,
    bool includeTrashed = false,
  });
}

abstract interface class SettingsRepository {
  Future<AppSettings> load();
  Future<void> save(AppSettings settings);
  Stream<AppSettings> watch();
}

/// 磁盘空间查询。
abstract interface class DiskSpace {
  /// [path] 所在卷的剩余可用空间（字节）。
  Future<int> freeBytes(String path);
}

/// 本机配置键值存储（SQLite 落地）：模型档位、监听标记、首启标记等。
/// 密钥同样经此存储（键加 `secret.` 前缀，见 [ConfigKeys]）。
abstract interface class ConfigStore {
  Future<String?> read(String key);
  Future<void> write(String key, String? value); // null = 删除
}

/// [ConfigStore] 中使用的键名。
///
/// 所有配置（含大模型 / 飞书凭据）统一进应用私有数据目录下的 SQLite
/// 数据库文件；密钥只是多一层 [secretPrefix] 前缀，读写语义与
/// `SecretKeys` 一一对应。
abstract final class ConfigKeys {
  /// 已安装的模型档位，值为 `low` / `medium` / `high`。
  static const modelTier = 'model.tier';

  /// 选用的实时字幕型号 id（模型目录键，见 LiveAsrOptionInfo）；未选择时无此键。
  static const liveAsrModel = 'model.live_asr';

  /// 用户是否手动选择/下载/删除过实时字幕型号，值为 `'true'`。
  ///
  /// 自动补默认（[ModelManager.ensureLiveAsrDefault]）不写此键，用来区分
  /// 「用户主动清空过」与「从未选择过」：前者重启后不再自动补。
  static const liveAsrChoiceTouched = 'model.live_asr_choice_touched';

  /// 上次退出时是否在监听，值为 `'true'` / `'false'`。
  static const listening = 'state.listening';

  /// 首次启动的默认设置是否已落库。
  static const firstLaunchDone = 'flags.firstLaunchDone';

  /// 上次已展示过更新说明的版本号（不含构建号，如 `0.4.0-alpha.4`）。
  static const changelogSeenVersion = 'flags.changelogSeenVersion';

  /// 旧版散落在钥匙串与小文件里的配置是否已完成一次性迁移。
  static const configMigrated = 'flags.configMigrated';

  /// 密钥键前缀：`secret.` + `SecretKeys` 中的键名。
  static const secretPrefix = 'secret.';

  /// 大模型 API Key（对应 `SecretKeys.llmApiKey`）。
  static const llmApiKey = '${secretPrefix}llm.api_key';

  /// 远程 ASR 可选鉴权 Key（对应 `SecretKeys.asrApiKey`）。
  static const asrApiKey = '${secretPrefix}asr.api_key';

  /// 飞书应用密钥（对应 `SecretKeys.feishuAppSecret`）。
  static const feishuAppSecret = '${secretPrefix}feishu.app_secret';
}

abstract interface class SummaryRepository {
  Future<void> save(DailySummary summary);

  /// 全部总结（无过滤无排序保证；启动路径对齐等全表扫描用）。
  Future<List<DailySummary>> all();

  Future<DailySummary?> byDay(DateTime day);
  Stream<DailySummary?> watchDay(DateTime day);
}

/// 每周总结仓储。周以 [WeeklySummary.weekStart]（周一）标识。
abstract interface class WeeklySummaryRepository {
  Future<void> save(WeeklySummary summary);

  Future<WeeklySummary?> byWeekStart(DateTime weekStart);
  Stream<WeeklySummary?> watchWeekStart(DateTime weekStart);
}
