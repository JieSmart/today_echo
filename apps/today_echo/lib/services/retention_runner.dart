/// 保留策略的执行节奏：启动跑一次，之后每 24 小时跑一次。
///
/// 与总结调度不同，清理不需要精确到分钟，普通 [Timer] 链式排期即可；
/// App 长期运行时每 24 小时触发，短生命周期则靠每次启动兜底。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';

/// 每日清理运行器。
final class RetentionRunner {
  RetentionRunner({
    required this._cleaner,
    required this._loadSettings,
    this._purgeTrash,
    this._onError,
  });

  final RetentionCleaner _cleaner;
  final Future<AppSettings> Function() _loadSettings;

  /// 「最近删除」到期清理（TrashPurgeRunner.scanAll，见 triage_service.dart），
  /// 与保留清理同一节奏执行（启动一次 + 每 24 小时一次）。
  final Future<void> Function()? _purgeTrash;
  final void Function(Object error, StackTrace stackTrace)? _onError;

  static const interval = Duration(days: 1);

  Timer? _timer;

  /// 是否已排定下一次清理。
  bool get isScheduled => _timer != null;

  /// 立即执行一次清理（异常经 [onError] 观测，不向外抛）。
  Future<RetentionReport?> runNow() async {
    final watch = Stopwatch()..start();
    EchoLog.verbose(EchoTag.retention, '开始一轮保留清理');
    RetentionReport? report;
    try {
      final settings = await _loadSettings();
      report = await _cleaner.clean(settings: settings);
    } catch (error, stackTrace) {
      EchoLog.error(EchoTag.retention, '保留清理失败', error, stackTrace);
      _onError?.call(error, stackTrace);
    }
    // 只在有删除（或失败）时打点：每 24 小时一轮、无删除时保持安静。
    final cleaned = report;
    if (cleaned != null &&
        (cleaned.deletedRawFiles > 0 ||
            cleaned.deletedDenoisedFiles > 0 ||
            cleaned.failedPaths.isNotEmpty)) {
      final failed = cleaned.failedPaths.isEmpty ? '' : '，失败 ${cleaned.failedPaths.length} 个';
      EchoLog.info(
        EchoTag.retention,
        '保留清理：删除原始 ${cleaned.deletedRawFiles} 个、'
        '降噪 ${cleaned.deletedDenoisedFiles} 个$failed',
      );
    } else if (cleaned != null) {
      EchoLog.debug(EchoTag.retention, '保留清理无删除项');
    }
    final purgeTrash = _purgeTrash;
    if (purgeTrash != null) {
      final purgeWatch = Stopwatch()..start();
      try {
        await purgeTrash();
        EchoLog.debug(EchoTag.retention, '最近删除到期清理完成（${purgeWatch.elapsedMilliseconds}ms）');
      } catch (error, stackTrace) {
        EchoLog.error(EchoTag.retention, '最近删除到期清理失败', error, stackTrace);
        _onError?.call(error, stackTrace);
      }
    }
    EchoLog.verbose(EchoTag.retention, '保留清理一轮结束（${watch.elapsedMilliseconds}ms）');
    return report;
  }

  /// 启动每日节奏：立即跑一次，之后每 [interval] 再跑。
  Future<void> start() async {
    EchoLog.info(EchoTag.retention, '启动保留清理节奏（启动一次 + 每 ${interval.inHours} 小时）');
    await runNow();
    _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    EchoLog.debug(EchoTag.retention, '保留清理下次触发将在 ${interval.inHours} 小时后');
    _timer = Timer(interval, () async {
      await runNow();
      if (_timer != null) {
        _schedule();
      }
    });
  }

  /// 停止每日节奏。
  void stop() {
    if (_timer != null) {
      EchoLog.info(EchoTag.retention, '停止保留清理节奏');
    }
    _timer?.cancel();
    _timer = null;
  }
}
