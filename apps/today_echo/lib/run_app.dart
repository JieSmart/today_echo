/// 真实 App 的启动流程：初始化 → 装配 → ProviderScope → 根组件。
///
/// [runTodayEchoApp] 供 main.dart 与集成测试共用（注入数据目录、初始设置、
/// 音频源）；Android 需要先初始化前台服务的通信端口。
///
/// macOS 多窗口模式：官方实验性 windowing API 要求主窗也由 Dart 侧
/// WindowController 自建并挂 `Window` widget（runWidget 而非 runApp）。
/// 非 macOS 平台（Android / 测试）保持 runApp 路径——windowing API 仅
/// 桌面存在，且 `WindowController` 构造在特性关闭时抛 UnsupportedError。
library;

import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' as riverpod;

import 'bootstrap/app_bootstrap.dart';
import 'platform/windowing_gate.dart';
import 'ui/app.dart';

/// windowing 模式的窗口树根构造器（由 main.dart 注入；见 [runTodayEchoApp]）。
///
/// 不能静态 import `ui/hud_window_root.dart`：它只含 main SDK 的实验类名
/// （WindowController），stable 编译会失败。main.dart 不被任何测试编译，
/// stable 路径（isWindowingRuntimeAvailable == false）永远不会触碰它。
typedef EchoWindowingRootBuilder = Widget Function(Widget child);

/// 装配并运行 App。
///
/// - [dataRootOverride]：数据根目录（集成测试注入临时目录）；
/// - [initialSettings]：数据库还没有设置行时写入的初始设置（跳过引导）；
/// - [frameSourceFactory]：替换音频输入源（测试用 WavFileFrameSource）；
/// - [enableDesktopShell]：是否启用托盘与关窗隐藏。
Future<void> runTodayEchoApp({
  Directory? dataRootOverride,
  AppSettings? initialSettings,
  AudioFrameSourceFactory? frameSourceFactory,
  bool enableDesktopShell = true,
  EchoWindowingRootBuilder? windowingRootBuilder,
}) async {
  WidgetsFlutterBinding.ensureInitialized();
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
  final app = riverpod.ProviderScope(overrides: assembly.overrides, child: const TodayEchoApp());
  if (isWindowingRuntimeAvailable && windowingRootBuilder != null) {
    // macOS 壳已改造为 windowing 模式（无模板主窗），主窗必须自建。
    // 构造器由 main.dart 注入（hud_window_root 只在 main SDK 可编译）。
    runWidget(windowingRootBuilder(app));
  } else {
    runApp(app);
  }
}

/// 音频源工厂的类型别名（与 bootstrap 的注入点一致）。
typedef AudioFrameSourceFactory = AudioFrameSource Function();
