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

  /// 设置 Dock 图标可见性（关窗驻留托盘用）。
  ///
  /// [visible] 为 false 时切 `.accessory`：Dock 图标消失、无应用菜单栏，
  /// 状态栏托盘仍在；恢复为 true 时切回 `.regular` 并激活应用（把主窗
  /// 带到前台）。只在 macOS 生效，其他平台为空操作语义由调用方保证。
  static Future<void> setDockVisible(bool visible) {
    return echoPlatformMethodChannel.invokeMethod<void>(
      EchoPlatformMethods.setDockVisible,
      <String, Object?>{'visible': visible},
    );
  }
}
