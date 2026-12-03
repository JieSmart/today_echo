/// 保留策略：按设置的保留天数清理原始音频（默认 30 天）与降噪音频（默认 90 天）。
/// 文字稿与总结永久保留，不受影响。
///
/// 结构分两层：
/// - [planRetention] 是纯函数：输入片段列表与当前时刻，输出删除计划 [RetentionPlan]
///   （不触碰文件系统，便于边界测试）；
/// - [RetentionCleaner] 是执行器：取全部片段 → 算计划 → 通过注入的 [FileDeleter] 删文件 →
///   把路径已清理的 Recording 更新回仓库（删除失败的文件对应的路径不清空）。
///
/// 路径约定（见 [Recording]）：`rawPath` 为空字符串表示原始文件已被清理；
/// `denoisedPath` 为空字符串表示降噪文件已被清理（null 表示从未降噪）。
/// 时间边界：片段开始时间距今「严格大于」保留天数才删除，正好等于保留天数时保留。
/// 即使原始音频被删，文字稿一旦已生成便永久可见；原始音频被删后流水线会跳过该片段。
library;

import 'package:clock/clock.dart';
import 'package:echo_logging/echo_logging.dart';

import '../contracts/storage.dart';
import '../models/app_settings.dart';
import '../models/recording.dart';

/// 可注入的文件删除接口（真实实现包装文件系统，测试用内存假件）。
abstract interface class FileDeleter {
  /// 删除 [path] 指向的文件；文件不存在时视为已删除（不抛异常）。
  Future<void> delete(String path);
}

/// 一个待处理片段的删除计划。
final class RetentionEntry {
  const RetentionEntry({required this.recording, this.rawPathToDelete, this.denoisedPathToDelete});

  /// 对应的片段记录。
  final Recording recording;

  /// 应删除的原始音频路径；null 表示保留。
  final String? rawPathToDelete;

  /// 应删除的降噪音频路径；null 表示保留。
  final String? denoisedPathToDelete;
}

/// 一次保留策略计算的结果。
final class RetentionPlan {
  const RetentionPlan({required this.entries});

  /// 每个需要处理的片段的删除计划（不需要处理的片段不在其中）。
  final List<RetentionEntry> entries;
}

/// 保留策略执行的结果统计。
final class RetentionReport {
  const RetentionReport({
    required this.deletedRawFiles,
    required this.deletedDenoisedFiles,
    required this.failedPaths,
  });

  final int deletedRawFiles;
  final int deletedDenoisedFiles;

  /// 删除失败的路径。
  final List<String> failedPaths;
}

/// 纯函数：计算哪些文件已超过保留期需要删除。
///
/// - 原始音频：`age > rawRetentionDays` 时删除（rawPath 非空才删）；
/// - 降噪音频：`age > denoisedRetentionDays` 时删除（denoisedPath 非空才删）；
/// - 年龄按 `now - startedAt` 计算，正好等于保留天数时保留。
RetentionPlan planRetention({
  required List<Recording> recordings,
  required DateTime now,
  required int rawRetentionDays,
  required int denoisedRetentionDays,
}) {
  final entries = <RetentionEntry>[];
  for (final recording in recordings) {
    final age = now.difference(recording.startedAt);
    final deleteRaw = age > Duration(days: rawRetentionDays) && recording.rawPath.isNotEmpty;
    final denoisedPath = recording.denoisedPath;
    final deleteDenoised =
        age > Duration(days: denoisedRetentionDays) &&
        denoisedPath != null &&
        denoisedPath.isNotEmpty;
    if (!deleteRaw && !deleteDenoised) {
      continue;
    }
    entries.add(
      RetentionEntry(
        recording: recording,
        rawPathToDelete: deleteRaw ? recording.rawPath : null,
        denoisedPathToDelete: deleteDenoised ? denoisedPath : null,
      ),
    );
  }
  return RetentionPlan(entries: entries);
}

/// 保留策略执行器。
final class RetentionCleaner {
  /// 创建执行器。[onError] 用于观测删除失败等异常。
  RetentionCleaner({required this._recordings, required this._fileDeleter, this._onError});

  final RecordingRepository _recordings;
  final FileDeleter _fileDeleter;
  final void Function(Object error, StackTrace stackTrace)? _onError;

  /// 执行一次清理（使用 [AppSettings] 中的保留天数），返回删除统计。
  Future<RetentionReport> clean({required AppSettings settings}) async {
    final watch = Stopwatch()..start();
    EchoLog.verbose(
      EchoTag.retention,
      '保留清理开始（原始保留 ${settings.rawRetentionDays} 天、降噪保留 ${settings.denoisedRetentionDays} 天）',
    );
    final all = await _recordings.all();
    final plan = planRetention(
      recordings: all,
      now: clock.now(),
      rawRetentionDays: settings.rawRetentionDays,
      denoisedRetentionDays: settings.denoisedRetentionDays,
    );
    EchoLog.debug(EchoTag.retention, '保留计划：扫描 ${all.length} 段，命中 ${plan.entries.length} 段需处理');
    var deletedRaw = 0;
    var deletedDenoised = 0;
    final failed = <String>[];
    for (final entry in plan.entries) {
      var rawDeleted = false;
      var denoisedDeleted = false;
      final rawPath = entry.rawPathToDelete;
      if (rawPath != null) {
        rawDeleted = await _delete(rawPath);
        if (rawDeleted) {
          deletedRaw++;
        } else {
          failed.add(rawPath);
        }
      }
      final denoisedPath = entry.denoisedPathToDelete;
      if (denoisedPath != null) {
        denoisedDeleted = await _delete(denoisedPath);
        if (denoisedDeleted) {
          deletedDenoised++;
        } else {
          failed.add(denoisedPath);
        }
      }
      if (rawDeleted || denoisedDeleted) {
        await _recordings.upsert(
          entry.recording.copyWith(
            rawPath: rawDeleted ? '' : null,
            denoisedPath: denoisedDeleted ? '' : null,
          ),
        );
      }
    }
    if (failed.isNotEmpty) {
      EchoLog.warning(EchoTag.retention, '保留清理有 ${failed.length} 个文件删除失败，路径保持原值待下次重试');
    }
    EchoLog.info(
      EchoTag.retention,
      '保留清理完成（删除原始 $deletedRaw 个、降噪 $deletedDenoised 个，'
      '失败 ${failed.length} 个，耗时 ${watch.elapsedMilliseconds}ms）',
    );
    EchoLog.verbose(EchoTag.retention, 'clean 返回（${watch.elapsedMilliseconds}ms）');
    return RetentionReport(
      deletedRawFiles: deletedRaw,
      deletedDenoisedFiles: deletedDenoised,
      failedPaths: failed,
    );
  }

  Future<bool> _delete(String path) async {
    try {
      await _fileDeleter.delete(path);
      return true;
    } catch (error, stackTrace) {
      EchoLog.error(EchoTag.retention, '删除过期音频失败（${_fileName(path)}）', error, stackTrace);
      _reportError(error, stackTrace);
      return false;
    }
  }

  void _reportError(Object error, StackTrace stackTrace) {
    final handler = _onError;
    if (handler != null) {
      handler(error, stackTrace);
    }
  }
}

/// 路径的文件名部分（日志不落完整本地路径）。
String _fileName(String path) {
  final index = path.lastIndexOf(RegExp(r'[/\\]'));
  return index < 0 ? path : path.substring(index + 1);
}
