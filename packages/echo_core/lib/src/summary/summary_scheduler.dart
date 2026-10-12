/// 每日总结的定时调度：到点为「当天」生成总结，并支持启动补跑。
///
/// - [nextRunAfter] 是纯函数：给定当前时刻与设置的时、分，返回下一次触发时间
///   （今天的时间点已过或正好等于当前时刻时，取明天）；
/// - [start] 先补跑（今天的时间点已过且当天没有总结 → 立即生成），再排定下一次定时器；
/// - [reschedule] 在设置变化后重新计算触发时间；[stop] 取消定时器。
///
/// 时间一律通过 `package:clock` 获取，定时器为普通 [Timer]，可在 fake_async 测试中驱动。
library;

import 'dart:async';

import 'package:clock/clock.dart';

import '../contracts/storage.dart';
import '../models/app_settings.dart';

/// 每日总结调度器。
final class SummaryScheduler {
  /// 创建调度器。
  ///
  /// [loadSettings] 提供总结时刻（summaryHour/summaryMinute）；[onTrigger] 为触发动
  /// 作（通常调用 [DailySummaryService.generateNow]）；[summaries] 用于补跑时判断当天
  /// 是否已有总结；[onError] 用于观测触发动作抛出的异常。
  SummaryScheduler({
    required this._loadSettings,
    required this._onTrigger,
    required this._summaries,
    this._onError,
  });

  final Future<AppSettings> Function() _loadSettings;
  final Future<void> Function(DateTime day) _onTrigger;
  final SummaryRepository _summaries;
  final void Function(Object error, StackTrace stackTrace)? _onError;

  Timer? _timer;
  var _running = false;

  /// 是否正在运行。
  bool get isRunning => _running;

  /// 计算下一次触发时间：今天 [hour]:[minute] 还没到就取今天，否则取明天。
  static DateTime nextRunAfter(DateTime now, int hour, int minute) {
    var candidate = DateTime(now.year, now.month, now.day, hour, minute);
    if (!candidate.isAfter(now)) {
      candidate = candidate.add(const Duration(days: 1));
    }
    return candidate;
  }

  /// 启动调度：先补跑当天遗漏的总结，再排定下一次触发。
  Future<void> start() async {
    if (_running) {
      return;
    }
    _running = true;
    await _catchUp();
    if (!_running) {
      return; // 补跑期间被 stop。
    }
    await _schedule();
  }

  /// 停止调度。
  void stop() {
    _timer?.cancel();
    _timer = null;
    _running = false;
  }

  /// 设置变化后重新计算下一次触发时间（先取消已有的定时器）。
  Future<void> reschedule() async {
    if (!_running) {
      return;
    }
    await _schedule();
  }

  /// 启动补跑：今天的时间点已过且当天没有总结时，立即补生成。
  Future<void> _catchUp() async {
    final now = clock.now();
    final settings = await _loadSettings();
    final todayRun = DateTime(
      now.year,
      now.month,
      now.day,
      settings.summaryHour,
      settings.summaryMinute,
    );
    if (todayRun.isAfter(now)) {
      return;
    }
    final today = DateTime(now.year, now.month, now.day);
    final existing = await _summaries.byDay(today);
    if (existing != null) {
      return;
    }
    await _safeTrigger(today);
  }

  Future<void> _schedule() async {
    _timer?.cancel();
    final now = clock.now();
    final settings = await _loadSettings();
    final next = nextRunAfter(now, settings.summaryHour, settings.summaryMinute);
    _timer = Timer(next.difference(now), () {
      _chain = _chain.then((_) => _fire());
    });
  }

  var _chain = Future<void>.value();

  Future<void> _fire() async {
    final now = clock.now();
    final today = DateTime(now.year, now.month, now.day);
    await _safeTrigger(today);
    if (_running) {
      await _schedule();
    }
  }

  Future<void> _safeTrigger(DateTime day) async {
    try {
      await _onTrigger(day);
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
    }
  }

  void _reportError(Object error, StackTrace stackTrace) {
    final handler = _onError;
    if (handler != null) {
      handler(error, stackTrace);
    }
  }
}
