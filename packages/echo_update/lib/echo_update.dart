/// 今日回响更新层（纯 Dart，不依赖 Flutter）。
///
/// - [GitHubReleaseChecker]：请求 GitHub Releases 列表，按 SemVer 比较版本、
///   按平台/ABI 匹配安装包资产。
/// - [DioUpdateDownloader]：把安装包流式下载到指定路径，支持进度、取消与
///   HTTP Range 续传。
library;

export 'src/github_release_checker.dart';
export 'src/update_downloader.dart';
