/// 应用重启：macOS 下用 `open -n` 拉起新进程后退出当前进程。
///
/// 迁移 / 切换数据根后必须重启才生效（drift 库已关、路径已换），而本应用
/// 常驻托盘、用户未必找得到再启动的入口，提供「立即重启」按钮。拉起失败
/// 降级为提示用户手动重启——绝不静默假成功。
library;

import 'dart:io';

import 'package:echo_core/echo_core.dart';

import '../services/crash_report/run_marker.dart';

/// 从可执行文件路径（`Platform.resolvedExecutable`）向上找最近的 `.app`
/// bundle 目录；不在 .app 内（如 flutter run 直跑）返回 null。
String? macAppBundlePath(String resolvedExecutable) {
  var dir = File(resolvedExecutable).parent;
  while (true) {
    if (dir.path.endsWith('.app')) {
      EchoLog.verbose(EchoTag.platform, '定位到 .app bundle（${dir.path.split('/').last}）');
      return dir.path;
    }
    final parent = dir.parent;
    if (parent.path == dir.path) {
      EchoLog.verbose(EchoTag.platform, '可执行文件不在 .app bundle 内');
      return null;
    }
    dir = parent;
  }
}

/// 重启 macOS 应用：`/usr/bin/open -n <bundle>` 拉起新进程后 `exit(0)`。
///
/// 返回 false（或抛错前的 false）表示未能拉起，调用方降级提示手动重启。
/// 非 macOS 一律 false。
Future<bool> restartApp() async {
  if (!Platform.isMacOS) {
    EchoLog.warning(EchoTag.platform, '当前平台不支持应用内重启');
    return false;
  }
  final bundle = macAppBundlePath(Platform.resolvedExecutable);
  if (bundle == null) {
    EchoLog.warning(EchoTag.platform, '不在 .app bundle 内运行，无法自动重启，请手动重启');
    return false;
  }
  EchoLog.info(EchoTag.platform, '尝试重启应用（open -n）');
  try {
    final process = await Process.start('/usr/bin/open', <String>['-n', bundle]);
    final exitCode = await process.exitCode;
    if (exitCode != 0) {
      EchoLog.warning(EchoTag.platform, 'open -n 拉起新进程失败（exit $exitCode），请手动重启');
      return false;
    }
    // 正常重启不是异常退出：先删 marker，避免新进程误弹崩溃提示。
    await RunMarker.current?.clear();
    EchoLog.info(EchoTag.platform, '新进程已拉起，退出当前进程');
    exit(0);
  } catch (error) {
    EchoLog.error(EchoTag.platform, '重启应用失败（${error.runtimeType}），请手动重启', error);
    return false;
  }
}
