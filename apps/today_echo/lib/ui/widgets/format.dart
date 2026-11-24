/// 界面通用的小型格式化工具：时长与时间。
///
/// 环 13 删掉 GlobalMaterialLocalizations 后，intl 日期符号数据失去了
/// 隐式初始化来源；这里显式补上（口径同环 5 日历 M11：用
/// `date_symbol_data_local.dart`，内建全部 locale 数据、同步生效），
/// 统一初始化，不在各调用点各自补。
library;

import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;
import 'package:intl/intl.dart';

/// 已触发过的初始化 future（幂等：重复调用复用同一个）。
Future<void>? _pendingInit;

/// 幂等地确保 intl 日期符号数据已加载，可重复调用，可在启动路径 await。
///
/// `date_symbol_data_local.dart` 的符号表内建，且一次调用即载入全部
/// locale（locale 参数实际被忽略；显式点名 zh/en 是声明本应用
/// supportedLocales 的两档，换 locale 无需重初始化）。数据填充在调用内
/// 同步完成，Future 只跨一个微任务。应用启动路径调用一次（把首次构建
/// 大符号表的开销移出首帧）；[formatDate]/[formatClock] 内部的同步兜底
/// 保证任何先于它的调用点（含测试直接调用）也不会走到未初始化状态。
Future<void> initDateFormats() => _pendingInit ??= _initDateFormats();

Future<void> _initDateFormats() async {
  await initializeDateFormatting('zh');
  await initializeDateFormatting('en');
}

/// 同步兜底：首次调用时立即触发 [initDateFormats]。
///
/// 由于符号表在 `initializeDateFormatting` 调用内同步填充完毕（Future
/// 只跨一个微任务），本函数返回后即可安全构造 DateFormat，无需等待。
void _ensureDateFormatting() {
  _pendingInit ??= _initDateFormats();
}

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
String formatClock(DateTime t, {String? locale}) {
  _ensureDateFormatting();
  return DateFormat.Hm(locale).format(t);
}

/// 日期显示：`M月d日 EEE`（跟随 locale 的格式由 DateFormat 决定）。
String formatDate(DateTime day, {String? locale}) {
  _ensureDateFormatting();
  return DateFormat.MMMEd(locale).format(day);
}
