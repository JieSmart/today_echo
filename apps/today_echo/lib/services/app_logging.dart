/// App 层的日志装配：把 EchoLog（echo_logging，内部 Talker）接到本进程，
/// 并把原生桥挂上。
///
/// 文件由 Dart 写（`<数据根>/logs/app.log`），原生不再写任何日志文件。
/// `main` 先 `install()`（只有控制台/等级），数据根解析后再 `attachFile`。
library;

import 'dart:async';
import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/foundation.dart' show kDebugMode;

import 'logging_settings.dart';
import 'native_log_bridge.dart';

final class AppLogging {
  AppLogging({EchoLogLevel? level, bool? console})
    : _level = level ?? (kDebugMode ? EchoLogLevel.debug : EchoLogLevel.info),
      _console = console ?? kDebugMode;

  EchoLogLevel _level;
  bool _console;
  File? _file;
  bool _installed = false;

  EchoLogLevel get level => _level;
  bool get consoleEnabled => _console;

  /// 安装日志中心与原生桥（幂等；重复调用只重新应用当前配置）。
  void install() {
    EchoLog.configure(level: _level, console: _console, file: _file);
    NativeLogBridge.install();
    unawaited(NativeLogBridge.attach(level: _level));
    _installed = true;
  }

  /// 启动早期（macOS 默认数据根）先把用户存的等级/控制台应用上。
  void applySettings(LoggingSettings settings) {
    _level = settings.level;
    _console = settings.console;
  }

  /// 数据根就绪后把文件 sink 指到 `logs/app.log`。
  void attachFile(File file) {
    _file = file;
    if (_installed) {
      EchoLog.configure(level: _level, console: _console, file: file);
    }
  }

  /// 设置页即时调整等级 / 控制台，并同步给原生桥。
  void setLevel(EchoLogLevel level) {
    _level = level;
    EchoLog.setLevel(level);
    unawaited(NativeLogBridge.setLogLevel(level));
  }

  void setConsole(bool enabled) {
    _console = enabled;
    EchoLog.setConsole(enabled);
  }

  /// 崩溃报告最近日志（主 isolate 的 Talker 历史）。
  List<String> recentLines({int maxLines = 200}) => EchoLog.recentLines(maxLines: maxLines);

  /// 未捕获异常统一入口。
  void handle(Object error, StackTrace? stackTrace, [String? message]) {
    EchoLog.error(EchoTag.backgroundError, message ?? '未捕获异常', error, stackTrace);
  }
}

/// 生产实例：debug 构建默认 debug + 控制台开；release 默认 info + 控制台关。
final AppLogging appLogging = AppLogging();
