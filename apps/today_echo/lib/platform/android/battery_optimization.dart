/// Android 国产 ROM 保活入口：忽略电池优化（只提供入口，不强制）。
///
/// 部分国产 ROM 会 aggressively 杀后台进程，导致前台服务也被回收；
/// 用户可自愿把 App 加入电池优化白名单。封装 flutter_foreground_task
/// 的查询与跳转，设置页只在 Android 上展示入口。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';

/// 当前是否已被用户加入电池优化白名单。
Future<bool> isIgnoringBatteryOptimizations() async {
  final ignoring = await FlutterForegroundTask.isIgnoringBatteryOptimizations;
  EchoLog.verbose(EchoTag.platform, '电池优化白名单状态：$ignoring');
  return ignoring;
}

/// 跳转系统的「忽略电池优化」授权对话框 / 设置页。
Future<void> requestIgnoreBatteryOptimization() async {
  EchoLog.info(EchoTag.platform, '请求忽略电池优化（跳转系统授权）');
  try {
    await FlutterForegroundTask.requestIgnoreBatteryOptimization();
    EchoLog.debug(EchoTag.platform, '已请求忽略电池优化');
  } catch (error, stackTrace) {
    EchoLog.error(EchoTag.platform, '请求忽略电池优化失败', error, stackTrace);
    rethrow;
  }
}
