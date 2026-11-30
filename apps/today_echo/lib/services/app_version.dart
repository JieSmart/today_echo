/// 当前应用的版本与平台信息：由装配层在启动时从 package_info_plus 与
/// device_info_plus 读取，供更新检查使用。
library;

import 'package:echo_core/echo_core.dart';

class AppVersionInfo {
  const AppVersionInfo({
    required this.version,
    required this.buildNumber,
    required this.platform,
    this.androidAbi,
  });

  /// 版本号（pubspec 的 `version` 去掉 `+构建号`），如 `0.4.0-alpha.2`。
  final String version;

  /// 构建号，如 `8`。
  final String buildNumber;

  final UpdatePlatform platform;

  /// Android 首选 ABI（如 `arm64-v8a`），用于选择 split APK；其他平台为 null。
  final String? androidAbi;

  /// 设置页展示用：`0.4.0-alpha.2 (8)`。
  String get display => buildNumber.isEmpty ? version : '$version ($buildNumber)';
}
