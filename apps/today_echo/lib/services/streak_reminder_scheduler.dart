/// 当晚无录音温和提醒调度：本地时间 21:30 检查一次。
///
/// App 常驻（macOS 托盘 / Android 前台服务主 isolate）期间，每天到点检查
/// 「今天还没有任何录音且设置开着」→ 发一条系统通知（复用现有 Notifier 通道，
/// 不另起通知设施）。通知失败只记日志。Timer 模式借鉴 SummaryScheduler
/// （nextRunAfter + 链式重排），时间经 `package:clock` 获取，可在 fake_async
/// 测试中驱动。启动补跑口径：今天 21:30 已过才补查一次（App 白天开着、
/// 21:30 前启动的正常路径只排定时器，不立即查）。
library;

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:echo_core/echo_core.dart';

/// 每日提醒检查时刻（本地时区）。
const streakReminderHour = 21;
const streakReminderMinute = 30;

/// 连续记录提醒调度器。
final class StreakReminderScheduler {
  /// 创建调度器。
  ///
  /// [loadSettings] 提供当前设置（streakReminderEnabled）；[recordings] 用于
  /// 检查今天是否已有录音（recordedDaysOfMonth 口径）；[notifier] 发系统通知；
  /// [reminderBody] 生成通知正文（app 层接 l10n；N 是从昨天往前数的连续
  /// 天数——今天没有录音时提醒文案里的值）；[onError] 观测异常。
  StreakReminderScheduler({
    required this.loadSettings,
    required this.recordings,
    required this.notifier,
    required this.reminderBody,
    required this.reminderTitle,
    this.onError,
  });

  final Future<AppSettings> Function() loadSettings;
  final RecordingRepository recordings;
  final Notifier notifier;

  /// 通知正文（app 层接 l10n 或固定文案）；参数是连续天数——今天没有
  /// 录音时这是从昨天往前数的值（今天还不算断）。
  final String Function(int streak) reminderBody;
  final String reminderTitle;
  final void Function(Object error, StackTrace stackTrace)? onError;

  Timer? _timer;
  var _running = false;

  /// 是否正在运行。
  bool get isRunning => _running;

  /// 启动调度：今天 21:30 已过则先补查一次，再排定下一次定时器。
  Future<void> start() async {
    if (_running) {
      EchoLog.verbose(EchoTag.retention, '当晚无录音提醒已在运行，忽略重复启动');
      return;
    }
    EchoLog.info(EchoTag.retention, '启动当晚无录音提醒（每天 21:30 检查）');
    _running = true;
    await _catchUp();
    if (!_running) {
      return; // 补查期间被 stop。
    }
    await _schedule();
  }

  /// 停止调度。
  void stop() {
    if (_running) {
      EchoLog.info(EchoTag.retention, '停止当晚无录音提醒');
    }
    _timer?.cancel();
    _timer = null;
    _running = false;
  }

  /// 启动补查：今天 21:30 已过才查（早上启动的正常路径不立即打扰）。
  Future<void> _catchUp() async {
    final now = clock.now();
    final todayRun = DateTime(
      now.year,
      now.month,
      now.day,
      streakReminderHour,
      streakReminderMinute,
    );
    if (todayRun.isAfter(now)) {
      EchoLog.debug(EchoTag.retention, '今天 21:30 未到，不补查，只排定时器');
      return;
    }
    EchoLog.debug(EchoTag.retention, '今天 21:30 已过，补查一次当晚录音情况');
    await _check();
  }

  Future<void> _schedule() async {
    _timer?.cancel();
    final now = clock.now();
    final next = nextStreakCheckAfter(now, streakReminderHour, streakReminderMinute);
    EchoLog.debug(
      EchoTag.retention,
      '当晚无录音提醒下次检查：${next.hour.toString().padLeft(2, '0')}:'
      '${next.minute.toString().padLeft(2, '0')}',
    );
    _timer = Timer(next.difference(now), () async {
      await _check();
      if (_running) {
        await _schedule();
      }
    });
  }

  /// 到点检查：今天没有录音且设置开着 → 温和提醒一次。
  Future<void> _check() async {
    final watch = Stopwatch()..start();
    try {
      final now = clock.now();
      final settings = await loadSettings();
      final today = DateTime(now.year, now.month, now.day);
      final days = await recordings.recordedDaysOfMonth(today.year, today.month);
      if (!shouldRemindStreak(
        recordedDays: days,
        now: now,
        reminderEnabled: settings.streakReminderEnabled,
      )) {
        EchoLog.debug(
          EchoTag.retention,
          '当晚无录音提醒跳过（开关=${settings.streakReminderEnabled ? '开' : '关'}、'
          '今天已有录音=${days.contains(today) ? '是' : '否'}）',
        );
        return;
      }
      // 今天没有录音：提醒文案里的 N 是从昨天往前数的值（今天还不算断）。
      final streak = await computeRecordingStreak(recordings, today);
      EchoLog.info(EchoTag.retention, '当晚无录音提醒：连续 $streak 天（设置开着，今天 0 段）');
      await notifier.show(title: reminderTitle, body: reminderBody(streak));
      EchoLog.debug(EchoTag.retention, '当晚无录音提醒已发送（${watch.elapsedMilliseconds}ms）');
    } catch (error, stackTrace) {
      EchoLog.error(EchoTag.retention, '当晚无录音提醒检查失败', error, stackTrace);
      onError?.call(error, stackTrace);
    }
  }
}
