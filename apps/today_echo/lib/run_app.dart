/// 真实 App 的启动流程：初始化 → 装配 → ProviderScope → 根组件。
///
/// [runTodayEchoApp] 供 main.dart 与集成测试共用（注入数据目录、初始设置、
/// 音频源）；Android 需要先初始化前台服务的通信端口。
library;

import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/widgets.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' as riverpod;

import 'bootstrap/app_bootstrap.dart';
import 'ui/app.dart';
import 'ui/widgets/format.dart';

/// 装配并运行 App。
///
/// - [dataRootOverride]：数据根目录（集成测试注入临时目录）；
/// - [initialSettings]：数据库还没有设置行时写入的初始设置（跳过引导）；
/// - [frameSourceFactory]：替换音频输入源（测试用 WavFileFrameSource）；
/// - [enableDesktopShell]：是否启用托盘、关窗隐藏与 HUD 小窗。
/// 返回 [AppAssembly]（一般调用方忽略；真机验收可拿 recorder 触发
/// 监听态做端到端验证）。
Future<AppAssembly?> runTodayEchoApp({
  Directory? dataRootOverride,
  AppSettings? initialSettings,
  AudioFrameSourceFactory? frameSourceFactory,
  bool enableDesktopShell = true,
}) async {
  WidgetsFlutterBinding.ensureInitialized();
  echoLog('启动', '应用启动（${Platform.operatingSystem}、${kDebugMode ? 'debug' : 'release'}）');
  if (Platform.isAndroid) {
    // 前台服务与主 isolate 的通信端口必须在 runApp 前初始化。
    FlutterForegroundTask.initCommunicationPort();
  }
  final bootstrap = AppBootstrap(
    dataRootOverride: dataRootOverride,
    initialSettings: initialSettings,
    frameSourceFactory: frameSourceFactory,
    enableDesktopShell: enableDesktopShell,
  );
  final assembly = await bootstrap.assemble();
  // 先把上次启动留下的原生崩溃导入现有报告存储，再挂 Dart 捕获：
  // 崩溃提示只读 store，导入必须发生在它之前（导入成功才删原生文件）。
  await assembly.nativeCrashScanner?.scan();
  // 首帧前挂上 Dart / Flutter 层崩溃捕获（数据根与版本信息此时已就绪）。
  assembly.crashCapture?.install();
  // intl 日期符号数据显式初始化（环 13 起无 GlobalMaterialLocalizations
  // 隐式来源）：符号表构建开销放在首帧之前；format.dart 内还有同步兜底。
  await initDateFormats();
  runApp(riverpod.ProviderScope(overrides: assembly.overrides, child: const TodayEchoApp()));
  return assembly;
}

/// 音频源工厂的类型别名（与 bootstrap 的注入点一致）。
typedef AudioFrameSourceFactory = AudioFrameSource Function();
