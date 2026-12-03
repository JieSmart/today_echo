/// 真实入口：初始化 → 装配 → ProviderScope → TodayEchoApp。
///
/// macOS 上 desktop_multi_window 的每个子窗是同进程独立 Flutter engine，
/// 都会重跑本 main：经 WindowController.fromCurrentEngine 读窗口参数
/// 分流——`hud:<主色调>` = HUD 小窗（ui/hud/hud_sub_app.dart），否则
/// 主 app。演示入口（内存假实现）在 main_demo.dart。
///
/// 崩溃与日志只落本机：Dart 行经 `NativeLogSink` 交给原生层写
/// `<数据根>/logs/native.log`，原生崩溃由 `NativeCrashReporter` 写
/// `<数据根>/crashes/native/`；不接任何云端上报。
library;

import 'dart:io';

import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';

import 'run_app.dart';
import 'services/native_log_sink.dart';
import 'ui/hud/hud_sub_app.dart';
import 'ui/hud/hud_window_protocol.dart';

void main(List<String> args) {
  // 第一行 `应用启动` 在数据根解析前就会产生：先把 sink 接到原生，
  // 原生侧用默认数据根开文件，装配完成后再切到真实路径。
  setEchoLogSink(NativeLogSink.write);
  // zone 兜底 + async Future 兜底都收口在 runGuardedApp（见 run_app.dart）。
  runGuardedApp(() => _run(args));
}

Future<void> _run(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isMacOS) {
    final controller = await WindowController.fromCurrentEngine();
    if (isHudWindowArgument(controller.arguments)) {
      return runHudSubApp(controller);
    }
  }
  await runTodayEchoApp();
}
