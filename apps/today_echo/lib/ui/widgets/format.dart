/// 界面通用的小型格式化工具：时长与时间。
library;

import 'package:intl/intl.dart';

/// 把 [Duration] 格式化为 `m:ss`（超过 1 小时为 `h:mm:ss`）。
String formatDuration(Duration d) {
  final total = d.inMilliseconds.abs();
  final h = total ~/ Duration.millisecondsPerHour;
  final m = (total % Duration.millisecondsPerHour) ~/ Duration.millisecondsPerMinute;
  final s = (total % Duration.millisecondsPerMinute) ~/ Duration.millisecondsPerSecond;
  final two = s.toString().padLeft(2, '0');
  if (h > 0) {
    return '$h:${m.toString().padLeft(2, '0')}:$two';
  }
  return '$m:$two';
}

/// 片段开始时间，只显示时:分。
String formatClock(DateTime t, {String? locale}) => DateFormat.Hm(locale).format(t);

/// 日期显示：`M月d日 EEE`（跟随 locale 的格式由 DateFormat 决定）。
String formatDate(DateTime day, {String? locale}) => DateFormat.MMMEd(locale).format(day);
