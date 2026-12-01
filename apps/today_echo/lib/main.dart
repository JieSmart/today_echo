/// 真实入口：初始化 → 装配 → ProviderScope → TodayEchoApp。
///
/// macOS 上 desktop_multi_window 的每个子窗是同进程独立 Flutter engine，
/// 都会重跑本 main：经 WindowController.fromCurrentEngine 读窗口参数
/// 分流——`hud:<主色调>` = HUD 小窗（ui/hud/hud_sub_app.dart），否则
/// 主 app。演示入口（内存假实现）在 main_demo.dart。
library;

import 'dart:async';
import 'dart:io';

import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:flutter/widgets.dart';

import 'run_app.dart';
import 'services/crash_report/crash_capture.dart';
import 'ui/hud/hud_sub_app.dart';
import 'ui/hud/hud_window_protocol.dart';

void main(List<String> args) {
  // zone 兜底：未捕获的 Dart 异步错误先汇入崩溃捕获，再继续正常启动流程。
  runZonedGuarded(
    () => _run(args),
    (error, stackTrace) => CrashCapture.reportZoneError(error, stackTrace),
  );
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
