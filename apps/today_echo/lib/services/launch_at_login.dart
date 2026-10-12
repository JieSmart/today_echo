/// 开机（登录）自启的落地：macOS 调 echo_platform 的 EchoPlatform；
/// Android 因系统不允许麦克风前台服务开机自启而为空操作。
///
/// 设置变化时由装配层订阅并调用 [apply]。
library;

import 'package:echo_core/echo_core.dart';
import 'package:echo_platform/echo_platform.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PlatformException;

/// 把 settings.launchAtStartup 应用到系统。
Future<void> applyLaunchAtLogin(AppSettings settings) async {
  if (defaultTargetPlatform != TargetPlatform.macOS) {
    return; // Android 无「登录自启」概念（14+ 禁止 mic 前台服务自启）。
  }
  try {
    await EchoPlatform.setLaunchAtLogin(settings.launchAtStartup);
  } on PlatformException {
    // macOS 13 以下不支持：忽略（设置页仍可开关，重启后不生效）。
  }
}
