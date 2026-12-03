/// 真实入口：初始化 → 装配 → ProviderScope → TodayEchoApp。
///
/// macOS 上 desktop_multi_window 的每个子窗是同进程独立 Flutter engine，
/// 都会重跑本 main：经 WindowController.fromCurrentEngine 读窗口参数
/// 分流——`hud:<主色调>` = HUD 小窗（ui/hud/hud_sub_app.dart），否则
/// 主 app。演示入口（内存假实现）在 main_demo.dart。
///
/// 日志与崩溃只落本机：
/// - Dart 日志经 Talker 统一收集，输出到原生 `native.log`；
/// - 原生崩溃由 `NativeCrashReporter` 写 `<数据根>/crashes/native/`；
/// - 不接任何云端上报，Talker 也不使用网络。
library;

import 'dart:io';

import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:talker/talker.dart';

import 'run_app.dart';
import 'services/native_log_sink.dart';
import 'ui/hud/hud_sub_app.dart';
import 'ui/hud/hud_window_protocol.dart';

/// Talker 的默认 logger 会加时间/标题前缀，落盘会破坏 `echoLog` 的原格式。
/// 用 observer 直接取 `TalkerData.message`，普通日志原样写 native.log；
/// 错误/异常才带上 Talker 生成的堆栈文本。
final class _NativeLogObserver extends TalkerObserver {
  const _NativeLogObserver();

  @override
  void onLog(TalkerData log) {
    NativeLogSink.write(log.message ?? '');
  }

  @override
  void onError(TalkerError err) {
    NativeLogSink.write(err.generateTextMessage());
  }

  @override
  void onException(TalkerException err) {
    NativeLogSink.write(err.generateTextMessage());
  }
}

/// 本地日志/异常收集器：Talker 只负责收集、分级与历史，输出交给原生
/// `NativeLogSink` 落盘；不使用网络，也不写 stdout。
final Talker _talker = Talker(
  settings: TalkerSettings(
    useConsoleLogs: false,
    useHistory: true,
    maxHistoryItems: 2000,
  ),
  observer: const _NativeLogObserver(),
);

void main(List<String> args) {
  // 第一行 `应用启动` 在数据根解析前就会产生：先把 sink 接到原生，
  // 原生侧用默认数据根开文件，装配完成后再切到真实路径。
  setEchoLogSink((line) => _talker.log(line));
  // zone 兜底 + async Future 兜底都收口在 runGuardedApp（见 run_app.dart）。
  runGuardedApp(
    () => _run(args),
    onError: (error, stackTrace) {
      _talker.handle(error, stackTrace, '未捕获异常');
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
