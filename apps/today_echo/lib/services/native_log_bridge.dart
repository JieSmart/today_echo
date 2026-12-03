/// 原生日志转发桥（Dart 侧）：原生只把日志送进来，不再自己写文件，
/// 也不再使用 os.Logger / NSLog / android.util.Log。
///
/// - 原生 → Dart：`log {level, tag, message}` → [EchoLog.recordExternalMap]；
/// - Dart → 原生：`attach`（触发原生缓冲刷新）、`setLogLevel`、
///   `setRunMarker` / `clearRunMarker` / `setCrashDirectory`。
library;

import 'dart:async';
import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:echo_platform/echo_platform.dart';
import 'package:flutter/services.dart';

final class NativeLogBridge {
  static const channel = MethodChannel('today_echo/native_log');

  static bool _installed = false;

  /// 安装原生 → Dart 的接收端（每个 engine 一次）。
  static void install() {
    if (_installed) return;
    _installed = true;
    channel.setMethodCallHandler((call) async {
      _receive(call, defaultTag: EchoTag.native);
      return null;
    });
    // echo_platform 插件（休眠断言 / 自启 / Dock / bookmark）也走同一出口。
    echoPlatformMethodChannel.setMethodCallHandler((call) async {
      _receive(call, defaultTag: EchoTag.platform);
      return null;
    });
  }

  static void _receive(MethodCall call, {required String defaultTag}) {
    if (call.method != 'log') return;
    final arguments = call.arguments;
    if (arguments is! Map) return;
    final level = arguments['level'];
    EchoLog.recordExternalMap({
      'time': DateTime.now().toIso8601String(),
      'level': _levelName(level is int ? level : 2),
      'tag': (arguments['tag'] as String?) ?? defaultTag,
      'message': (arguments['message'] as String?) ?? '',
    });
  }

  /// 通知原生层 Dart 已就绪并下发等级；原生收到后把缓冲的早期日志刷过来。
  ///
  /// 窗口的 native_log handler 在 MainFlutterWindow.awakeFromNib 里注册，
  /// Dart main 可能先跑到这里：通道未就绪时短重试，等就绪后再 flush（否则
  /// 启动早期的原生缓冲会一直留在内存里）。
  static Future<void> attach({required EchoLogLevel level}) async {
    if (!Platform.isMacOS && !Platform.isAndroid) return;
    for (var attempt = 0; attempt < 20; attempt++) {
      try {
        await channel.invokeMethod<void>('attach', {'level': level.severity});
        await setLogLevel(level);
        EchoLog.debug('原生', 'native_log attach 完成（第 ${attempt + 1} 次尝试）');
        return;
      } catch (error) {
        if (attempt == 19) {
          EchoLog.debug('原生', 'native_log attach 放弃：$error');
          return;
        }
        // 通道未注册时 macOS 可能抛 MissingPluginException，也可能抛
        // PlatformException(channel-error)；两者都重试。
        EchoLog.verbose('原生', 'native_log attach 未就绪（第 ${attempt + 1} 次），100ms 后重试');
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }
  }

  /// 下发等级（0 verbose … 5 critical）；原生未达等级的日志不再转发。
  static Future<void> setLogLevel(EchoLogLevel level) async {
    if (!Platform.isMacOS && !Platform.isAndroid) return;
    try {
      await channel.invokeMethod<void>('setLogLevel', {'level': level.severity});
    } catch (_) {
      // 通道不可用：下次 attach 再对齐。
    }
  }

  /// 告诉原生层异常退出 marker 路径（macOS）。
  static Future<void> setRunMarker(String path) async {
    if (!Platform.isMacOS) return;
    try {
      await channel.invokeMethod<void>('setRunMarker', {'path': path});
    } catch (_) {}
  }

  /// 正常退出时清除原生记录的 marker 路径。
  static Future<void> clearRunMarker() async {
    if (!Platform.isMacOS) return;
    try {
      await channel.invokeMethod<void>('clearRunMarker');
    } catch (_) {}
  }

  /// 把原生崩溃文件目录对齐到 Dart 数据根（macOS）。
  static Future<void> setCrashDirectory(String path) async {
    if (!Platform.isMacOS) return;
    try {
      await channel.invokeMethod<void>('setCrashDirectory', {'path': path});
    } catch (_) {}
  }

  static String _levelName(int severity) => switch (severity) {
    0 => EchoLogLevel.verbose.name,
    1 => EchoLogLevel.debug.name,
    2 => EchoLogLevel.info.name,
    3 => EchoLogLevel.warning.name,
    4 => EchoLogLevel.error.name,
    _ => EchoLogLevel.critical.name,
  };
}
