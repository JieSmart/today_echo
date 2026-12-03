/// Dart 日志的 macOS 原生出口：把 `echoLog` 的每一行交给原生 `NativeLog`，
/// 由它统一落 `logs/native.log` 并写 unified logging
/// （`log show --predicate 'subsystem == "cn.jiedev.todayEcho"'`）。
///
/// 本通道任何失败（非 macOS、通道未注册、主引擎未就绪）都静默吞掉，
/// 不影响业务。
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

final class NativeLogSink {
  static const channel = MethodChannel('today_echo/native_log');

  /// 通道在窗口/引擎就绪前不可用：先把启动早期日志排队，等
  /// `setLogFile` 成功后再按顺序补发，避免第一行「应用启动」丢掉。
  static final List<String> _pending = <String>[];
  static bool _ready = false;
  static const int _maxPending = 500;

  /// 写一行到原生日志；macOS 走 unified logging，Android 走 logcat + 文件。
  static void write(String line) {
    if (!Platform.isMacOS && !Platform.isAndroid) return;
    if (!_ready) {
      if (_pending.length < _maxPending) _pending.add(line);
      return;
    }
    _send(line);
  }

  static void _send(String line) {
    unawaited(channel.invokeMethod<void>('write', {'line': line}).catchError((_) {}));
  }

  /// 注册原生层日志文件（`<dataRoot>/logs/native.log`）。原生层
  /// 之后会把每条 Flutter / 原生日志追加写入该文件，崩溃诊断包直接读取。
  static Future<void> setLogFile(String path) async {
    if (!Platform.isMacOS && !Platform.isAndroid) return;
    try {
      await channel.invokeMethod<void>('setLogFile', {'path': path});
      _ready = true;
      if (_pending.isNotEmpty) {
        final queued = List<String>.of(_pending);
        _pending.clear();
        for (final line in queued) {
          _send(line);
        }
      }
    } catch (_) {
      // 通道不可用（测试 / 非桌面宿主）：原生日志仍只走系统日志。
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
