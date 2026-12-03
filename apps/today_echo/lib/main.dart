/// 真实入口：初始化 → 装配 → ProviderScope → TodayEchoApp。
///
/// macOS 上 desktop_multi_window 的每个子窗是同进程独立 Flutter engine，
/// 都会重跑本 main：经 WindowController.fromCurrentEngine 读窗口参数
/// 分流——`hud:<主色调>` = HUD 小窗（ui/hud/hud_sub_app.dart），否则
/// 主 app。演示入口（内存假实现）在 main_demo.dart。
///
/// 日志与崩溃只落本机：
/// - Dart 日志经 EchoLog（内部 Talker）统一收集，写 `<数据根>/logs/app.log`；
/// - 原生层只做转发，不再使用系统日志工具；
/// - 原生崩溃由 `NativeCrashReporter` 写 `<数据根>/crashes/native/`；
/// - 不接任何云端上报，Talker 也不使用网络。
library;

import 'dart:io';

import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/widgets.dart';

import 'run_app.dart';
import 'services/app_logging.dart';
import 'services/logging_settings.dart';
import 'ui/hud/hud_sub_app.dart';
import 'ui/hud/hud_window_protocol.dart';

void main(List<String> args) {
  // 第一行 `应用启动` 在数据根解析前就会产生：EchoLog 先接住（控制台 +
  // 历史），数据根就绪后再把文件 sink 指到 logs/app.log。macOS 默认数据根
  // 可同步读，提前应用用户存的等级/控制台；自定义数据根在 bootstrap 再应用。
  final home = Platform.environment['HOME'];
  if (home != null && home.isNotEmpty) {
    final early = readLoggingSettingsSync(
      File('$home/.today_echo/config/logging.json'),
      debug: kDebugMode,
    );
    if (early != null) appLogging.applySettings(early);
    // 默认数据根可在 binding 前确定：先接默认 app.log，让原生早期 flush
    // 与装配第一行直接落盘；自定义数据根在 bootstrap 再切到真实路径。
    appLogging.attachFile(File('$home/.today_echo/logs/app.log'));
  }
  // zone 兜底 + async Future 兜底都收口在 runGuardedApp（见 run_app.dart）。
  // binding、日志安装与 runApp 必须在同一个 zone：binding 在 guard 外初始化、
  // runApp 在 guard 内调用会触发 Flutter 的 Zone mismatch（debug 下会被
  // CrashCapture 当成崩溃落盘）。
  runGuardedApp(
    () {
      WidgetsFlutterBinding.ensureInitialized();
      appLogging.install();
      return _run(args);
    },
    onError: (error, stackTrace) {
      appLogging.handle(error, stackTrace, '未捕获异常');
    },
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
