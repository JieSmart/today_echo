/// Dart 日志的 macOS 原生通道：把 `echoLog` 的每一行额外写进 unified
/// logging（`log show --predicate 'subsystem == "cn.jiedev.todayEcho"'`）。
///
/// 只是额外通道：文件 sink 仍原样写 `logs/app.log`，本通道任何失败
/// （非 macOS、通道未注册、主引擎未就绪）都静默吞掉，不影响业务。
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

final class NativeLogSink {
  static const channel = MethodChannel('today_echo/native_log');

  /// 写一行到 macOS unified logging；非 macOS 直接跳过。
  static void write(String line) {
    if (!Platform.isMacOS) return;
    unawaited(channel.invokeMethod<void>('write', {'line': line}).catchError((_) {}));
  }

  /// 注册原生层日志文件（`<dataRoot>/logs/native.log`）。原生 `NativeLog`
  /// 之后会把每条日志追加写入该文件，崩溃诊断包直接读取。
  static Future<void> setLogFile(String path) async {
    if (!Platform.isMacOS) return;
    try {
      await channel.invokeMethod<void>('setLogFile', {'path': path});
    } catch (_) {
      // 通道不可用（测试 / 非 mac 宿主）：原生日志仍只走 unified logging。
    }
  }

  /// 告诉原生层当前进程的 marker 路径，供 `applicationWillTerminate` /
  /// `atexit` 正常退出时删除。
  static Future<void> setRunMarker(String path) async {
    if (!Platform.isMacOS) return;
    try {
      await channel.invokeMethod<void>('setRunMarker', {'path': path});
    } catch (_) {
      // 原生通道不可用：Dart 侧 onQuit 仍会删除 marker，不阻断启动。
    }
  }

  /// 正常退出时清除原生层记录的 marker 路径（文件由 Dart 侧删除）。
  static Future<void> clearRunMarker() async {
    if (!Platform.isMacOS) return;
    try {
      await channel.invokeMethod<void>('clearRunMarker');
    } catch (_) {
      // 原生层不在（测试 / 非 mac 宿主）时忽略。
    }
  }

  /// 把 C 信号处理器的落盘目录对齐到 Dart `EchoPaths.nativeCrashes`，
  /// 自定义数据根时原生崩溃文件仍能被 `NativeCrashScanner` 找到。
  static Future<void> setCrashDirectory(String path) async {
    if (!Platform.isMacOS) return;
    try {
      await channel.invokeMethod<void>('setCrashDirectory', {'path': path});
    } catch (_) {
      // 原生层仍使用 NSHomeDirectory 默认目录；不影响默认数据根场景。
    }
  }
}
