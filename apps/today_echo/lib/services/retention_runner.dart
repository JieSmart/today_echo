/// 保留策略的执行节奏：启动跑一次，之后每 24 小时跑一次。
///
/// 与总结调度不同，清理不需要精确到分钟，普通 [Timer] 链式排期即可；
/// App 长期运行时每 24 小时触发，短生命周期则靠每次启动兜底。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';

/// 每日清理运行器。
final class RetentionRunner {
  RetentionRunner({required this._cleaner, required this._loadSettings, this._onError});

  final RetentionCleaner _cleaner;
  final Future<AppSettings> Function() _loadSettings;
  final void Function(Object error, StackTrace stackTrace)? _onError;

  static const interval = Duration(days: 1);

  Timer? _timer;

  /// 是否已排定下一次清理。
  bool get isScheduled => _timer != null;

  /// 立即执行一次清理（异常经 [onError] 观测，不向外抛）。
  Future<RetentionReport?> runNow() async {
    try {
      final settings = await _loadSettings();
      return await _cleaner.clean(settings: settings);
    } catch (error, stackTrace) {
      _onError?.call(error, stackTrace);
      return null;
    }
  }

  /// 启动每日节奏：立即跑一次，之后每 [interval] 再跑。
  Future<void> start() async {
    await runNow();
    _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    _timer = Timer(interval, () async {
      await runNow();
      if (_timer != null) {
        _schedule();
      }
    });
  }

  /// 停止每日节奏。
  void stop() {
    _timer?.cancel();
    _timer = null;
  }
}
