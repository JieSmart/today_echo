/// 本地持久化的契约：录音片段、文字稿、每日总结、设置。实现在 echo_data（drift + SQLite）。
library;

import '../models/app_settings.dart';
import '../models/daily_summary.dart';
import '../models/recording.dart';
import '../models/transcript.dart';
import '../models/triage.dart';
export '../models/triage.dart';
abstract interface class RecordingRepository {
  Future<void> upsert(Recording recording);
  Future<Recording?> byId(String id);

  /// 某一天（本地时区）开始的所有片段，按开始时间升序。
  Future<List<Recording>> byDay(DateTime day);

  /// 还没处理完的片段（recorded / denoised / failed），按开始时间升序。
  Future<List<Recording>> pending();

  /// 全部片段，按开始时间升序（供保留策略清理使用）。
  Future<List<Recording>> all();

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
  Future<List<TranscriptHit>> search(String query, {int limit = 50});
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

abstract interface class SummaryRepository {
  Future<void> save(DailySummary summary);
  Future<DailySummary?> byDay(DateTime day);
  Stream<DailySummary?> watchDay(DateTime day);
}
