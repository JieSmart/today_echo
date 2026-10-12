/// `EchoPlatform` 平台接口：开机自启动（macOS SMAppService.mainApp）等
/// 与 `SleepGuard` 生命周期无关的平台能力封装。
library;

import 'channel.dart';

/// echo_platform 平台接口（静态方法）。
abstract final class EchoPlatform {
  /// 设置开机自启动。
  ///
  /// - macOS 13+：通过 `SMAppService.mainApp` 注册/注销；
  /// - 低于 macOS 13：抛出 `PlatformException`，code 为 `unsupported`。
  static Future<void> setLaunchAtLogin(bool enable) {
    return echoPlatformMethodChannel.invokeMethod<void>(
      EchoPlatformMethods.setLaunchAtLogin,
      <String, Object?>{'enable': enable},
    );
  }

  /// 查询开机自启动是否已启用（macOS 13+；低于 13 抛 `unsupported`）。
  static Future<bool> isLaunchAtLogin() async {
    return await echoPlatformMethodChannel.invokeMethod<bool>(
          EchoPlatformMethods.isLaunchAtLogin,
        ) ??
        false;
  }
}
