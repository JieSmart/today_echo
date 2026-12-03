/// 真实入口：初始化 → 装配 → ProviderScope → TodayEchoApp。
///
/// macOS 上 desktop_multi_window 的每个子窗是同进程独立 Flutter engine，
/// 都会重跑本 main：经 WindowController.fromCurrentEngine 读窗口参数
/// 分流——`hud:<主色调>` = HUD 小窗（ui/hud/hud_sub_app.dart），否则
/// 主 app。演示入口（内存假实现）在 main_demo.dart。
library;

import 'dart:io';

import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:echo_core/echo_core.dart';
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/widgets.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import 'run_app.dart';
import 'services/native_log_sink.dart';
import 'ui/hud/hud_sub_app.dart';
import 'ui/hud/hud_window_protocol.dart';

/// 构建期注入的 Sentry DSN；为空时完全不初始化 Sentry（行为与旧版一致）。
const String _sentryDsn = String.fromEnvironment('SENTRY_DSN');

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
      // HUD 是同进程的独立 engine：先分流再初始化 Sentry，避免子引擎
      // 重复装原生崩溃处理器、重复上报。
      return runHudSubApp(controller);
    }
  }

  final dsn = _sentryDsn.trim();
  if (dsn.isEmpty) {
    // 没有配置 DSN 时不碰 Sentry：本地日志/崩溃采集路径保持原样。
    await runTodayEchoApp();
    return;
  }

  final release = await _sentryRelease();
  var appStarted = false;
  try {
    await SentryFlutter.init(
      (options) {
        options.dsn = dsn;
        options.environment = kReleaseMode ? 'production' : 'debug';
        if (release != null) options.release = release;
        options.enableNativeCrashHandling = true;
        options.attachStacktrace = true;
        options.tracesSampleRate = 0;
        options.debug = false;
      },
      appRunner: () async {
        appStarted = true;
        await runTodayEchoApp();
      },
    );
  } catch (_) {
    // Sentry 初始化失败不能把 App 拦在启动前：退回无 Sentry 的原有启动。
    if (!appStarted) await runTodayEchoApp();
  }
}

/// 上报用 release（`<version>+<build>`）；版本信息拿不到就留空，不阻断启动。
Future<String?> _sentryRelease() async {
  try {
    final info = await PackageInfo.fromPlatform();
    if (info.version.isEmpty) return null;
    return '${info.version}+${info.buildNumber}';
  } catch (_) {
    return null;
  }
}
