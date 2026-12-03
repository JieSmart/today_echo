/// Android 磁盘剩余空间：MethodChannel 调原生 StatFs（实现在 MainActivity.kt）。
///
/// macOS 由 `df` 查询（echo_data 的 DfDiskSpace）；Android 没有可靠的纯 Dart
/// 方案，故走平台通道。通道 handler 注册在主引擎上，仅在主 isolate 可用。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/services.dart';

/// App 自有平台通道名（与 MainActivity.kt 中的注册一致）。
const kEchoPlatformChannelName = 'cn.jiedev.today_echo/platform';

/// [DiskSpace] 的 Android 实现（StatFs）。
final class MethodChannelDiskSpace implements DiskSpace {
  MethodChannelDiskSpace({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(kEchoPlatformChannelName);

  final MethodChannel _channel;

  /// 通道方法名。
  static const freeDiskSpaceMethod = 'freeDiskSpace';

  @override
  Future<int> freeBytes(String path) async {
    final watch = Stopwatch()..start();
    try {
      final result = await _channel.invokeMethod<int>(freeDiskSpaceMethod, path);
      if (result == null) {
        throw PlatformException(code: 'null_result', message: '原生层未返回磁盘剩余空间');
      }
      EchoLog.debug(EchoTag.platform, 'Android 磁盘剩余 $result 字节（${watch.elapsedMilliseconds}ms）');
      return result;
    } catch (error, stackTrace) {
      EchoLog.error(EchoTag.platform, '查询 Android 磁盘剩余空间失败', error, stackTrace);
      rethrow;
    }
  }
}

/// 磁盘空间不可用时的占位实现（widget 测试 / 桌面兜底）。
final class FailingDiskSpace implements DiskSpace {
  const FailingDiskSpace();

  @override
  Future<int> freeBytes(String path) async {
    EchoLog.warning(EchoTag.platform, '当前环境无法查询磁盘空间（占位实现）');
    throw UnsupportedError('当前环境无法查询磁盘空间');
  }
}
