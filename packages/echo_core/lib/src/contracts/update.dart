/// 应用更新检查的契约：版本信息、安装包资产与检查接口。
///
/// 版本比较、GitHub API 请求、安装包下载都在 `echo_update` 实现；本文件
/// 只描述跨模块共享的领域类型，保持 echo_core 无网络依赖。
library;

/// 需要检查更新的平台。
enum UpdatePlatform { android, macOS }

/// 一次发布里的一个可下载资产（安装包）。
class ReleaseAsset {
  const ReleaseAsset({required this.name, required this.url, required this.size});

  /// 资产文件名，如 `today_echo-0.4.0-alpha.2-android-arm64.apk`。
  final String name;

  /// 下载地址（GitHub Release 资产直链）。
  final Uri url;

  /// 字节数；0 表示发布方未提供。
  final int size;

  @override
  String toString() => 'ReleaseAsset($name, $size bytes)';
}

/// 一个已发布的版本（从发布方 API 解析而来）。
class ReleaseInfo {
  const ReleaseInfo({
    required this.tagName,
    required this.version,
    required this.notes,
    required this.publishedAt,
    required this.prerelease,
    required this.assets,
  });

  /// 原始 tag，如 `v0.4.0-alpha.2`。
  final String tagName;

  /// 去掉 `v` 前缀的语义版本，如 `0.4.0-alpha.2`。
  final String version;

  /// 发布说明（markdown 原文）。
  final String notes;

  final DateTime publishedAt;

  /// 发布方标记的预发布。
  final bool prerelease;

  final List<ReleaseAsset> assets;

  @override
  String toString() => 'ReleaseInfo($tagName, prerelease=$prerelease, assets=${assets.length})';
}

/// 检查结果：已是最新，或有可用更新。
enum UpdateAvailability { upToDate, available }

/// 版本检查结果。
class UpdateCheckResult {
  const UpdateCheckResult.upToDate({required this.currentVersion})
    : availability = UpdateAvailability.upToDate,
      latest = null,
      asset = null;

  const UpdateCheckResult.available({
    required this.currentVersion,
    required ReleaseInfo this.latest,
    required ReleaseAsset this.asset,
  }) : availability = UpdateAvailability.available;

  /// 检查时使用的当前版本（不含构建号）。
  final String currentVersion;

  final UpdateAvailability availability;

  /// 有更新时为新版本信息，否则为 null。
  final ReleaseInfo? latest;

  /// 有更新时为匹配当前平台的安装包，否则为 null。
  final ReleaseAsset? asset;
}

/// 版本检查接口：`echo_update` 的 GitHub 实现由装配层注入。
abstract interface class UpdateChecker {
  /// [currentVersion] 为当前应用版本（不含构建号）；[androidAbi] 用于在
  /// Android 上选择 split APK（如 `arm64-v8a`），非 Android 平台忽略。
  Future<UpdateCheckResult> check({
    required String currentVersion,
    required UpdatePlatform platform,
    String? androidAbi,
  });

  /// 按版本号取单条发布记录（用于展示该版本的更新说明）。
  ///
  /// [version] 不含或含 `v` 前缀均可，实现统一按 `v<version>` 请求
  /// `/releases/tags/<tag>`；该 tag 没有发布记录时返回 null，其他非 200
  /// 响应抛 [UpdateException]。
  Future<ReleaseInfo?> releaseForVersion(String version);
}

/// 版本检查失败（网络、限流、响应异常等）。
class UpdateException implements Exception {
  const UpdateException(this.message, {this.statusCode});

  final String message;

  /// HTTP 状态码（网络层失败时为 null）。
  final int? statusCode;

  @override
  String toString() => 'UpdateException($message${statusCode == null ? '' : ', HTTP $statusCode'})';
}
