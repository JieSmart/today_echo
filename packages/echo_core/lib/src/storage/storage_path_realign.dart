/// 数据根变更后的库内路径对齐：把指向旧数据根的绝对路径改写到当前数据根。
///
/// 背景（2026-10-28 真机事故）：设置页迁移数据根后，录音文件搬到新根、
/// 数据库经 `VACUUM INTO` 快照落新位置，但 `recordings.raw_path` /
/// `denoised_path` 与 `summaries.local_path` 里记的仍是旧根绝对路径——
/// 重转写读不到降噪文件（报「只支持 16 kHz WAV，实际 0 Hz」）、卡内回放、
/// 总结「打开本地文件」同样失效。
///
/// 为什么放在启动而不是迁移器里：迁移写完指针后应用仍在旧库上继续服务，
/// 新根的库是快照文件，当时无处落笔；而迁移「重启生效」的既有语义恰好
/// 给了启动对齐一个确定时点。每次启动都跑、幂等：已在当前根下的路径
/// 原样跳过，改不动的（目标文件也缺失）保持原值，交由读侧的存在性检查
/// 给出人话错误。
library;

import 'package:echo_logging/echo_logging.dart';

import '../contracts/storage.dart';

/// 数据根下的目录标记：库内路径按「最后一个目录标记 + 其后剩余段」映射到
/// 当前根的同名相对位置。raw 目录下还有日期子目录，剩余段整体保留。
const _dataDirMarkers = ['raw', 'denoised', 'summaries'];

/// 把一条指向旧数据根的库内路径映射到 [currentRoot] 下的对应文件。
///
/// 规则：路径为空、已在 [currentRoot] 下、或不含任何数据目录标记时返回
/// null（无需改写或无法推断）；命中标记时映射到当前根同相对位置，仅当
/// [targetExists] 确认目标文件存在才返回新路径——目标缺失说明文件真被
/// 清理了或布局不符，保持原值不猜（raw 的路径不往 denoised 落）。
String? realignedDataPath({
  required String storedPath,
  required String currentRoot,
  required bool Function(String candidatePath) targetExists,
}) {
  final root = _stripTrailingSeparators(currentRoot);
  final stored = storedPath.trim();
  if (root.isEmpty || stored.isEmpty) {
    return null;
  }
  if (stored == root || stored.startsWith('$root/')) {
    return null; // 已在当前数据根下。
  }
  // 取最深（下标最大）的目录标记：路径里出现同名片段时按最里层理解。
  var bestDir = '';
  var bestIndex = -1;
  for (final dir in _dataDirMarkers) {
    final index = stored.lastIndexOf('/$dir/');
    if (index > bestIndex) {
      bestIndex = index;
      bestDir = dir;
    }
  }
  if (bestIndex < 0) {
    return null;
  }
  final candidate = '$root/$bestDir/${stored.substring(bestIndex + bestDir.length + 2)}';
  return targetExists(candidate) ? candidate : null;
}

/// 库内路径对齐执行器：扫描全部录音与总结，改写指向旧数据根的路径。
final class StoragePathRealigner {
  /// [fileExists] 由装配层注入（dart:io 不进 core）。
  StoragePathRealigner({
    required this._recordings,
    required this._summaries,
    required this._currentRoot,
    required this._fileExists,
  });

  final RecordingRepository _recordings;
  final SummaryRepository _summaries;
  final String _currentRoot;
  final bool Function(String path) _fileExists;

  /// 执行对齐，返回改写的路径条数（录音与总结合计）。
  Future<int> run() async {
    final watch = Stopwatch()..start();
    EchoLog.verbose(EchoTag.startup, '数据路径对齐开始');
    var fixed = 0;
    final recordings = await _recordings.all();
    var recordingSkips = 0;
    for (final recording in recordings) {
      final rawPath = realignedDataPath(
        storedPath: recording.rawPath,
        currentRoot: _currentRoot,
        targetExists: _fileExists,
      );
      final denoisedPath = recording.denoisedPath == null
          ? null
          : realignedDataPath(
              storedPath: recording.denoisedPath!,
              currentRoot: _currentRoot,
              targetExists: _fileExists,
            );
      if (rawPath == null && denoisedPath == null) {
        recordingSkips++;
        continue;
      }
      await _recordings.upsert(recording.copyWith(rawPath: rawPath, denoisedPath: denoisedPath));
      fixed += (rawPath == null ? 0 : 1) + (denoisedPath == null ? 0 : 1);
    }
    final summaries = await _summaries.all();
    var summarySkips = 0;
    for (final summary in summaries) {
      final localPath = summary.localPath == null
          ? null
          : realignedDataPath(
              storedPath: summary.localPath!,
              currentRoot: _currentRoot,
              targetExists: _fileExists,
            );
      if (localPath == null) {
        summarySkips++;
        continue;
      }
      await _summaries.save(summary.copyWith(localPath: localPath));
      fixed++;
    }
    if (fixed > 0) {
      EchoLog.info(EchoTag.startup, '数据路径对齐：修正 $fixed 条指向旧数据根的路径');
    }
    EchoLog.verbose(
      EchoTag.startup,
      '数据路径对齐完成（片段 ${recordings.length} 条、改写/跳过 ${recordings.length - recordingSkips}/$recordingSkips；'
      '总结 ${summaries.length} 条、改写/跳过 ${summaries.length - summarySkips}/$summarySkips；'
      '共修正 $fixed 条，耗时 ${watch.elapsedMilliseconds}ms）',
    );
    return fixed;
  }
}

String _stripTrailingSeparators(String path) {
  var result = path.trim();
  while (result.length > 1 && result.endsWith('/')) {
    result = result.substring(0, result.length - 1);
  }
  return result;
}
