/// GitHub Releases 版本检查：拉取公开 release 列表，按 SemVer 选出比当前
/// 版本更新的最高版本，并匹配当前平台的安装包资产。
library;

import 'package:dio/dio.dart';
import 'package:echo_core/echo_core.dart';
import 'package:pub_semver/pub_semver.dart';

/// 基于 GitHub Releases API 的版本检查器。
///
/// 匿名请求（公开仓库无需 token）；GitHub 对匿名请求限流 60 次/小时/IP，
/// 403 + `x-ratelimit-remaining: 0` 会映射为可读错误。发布列表按版本号
/// 而非发布时间取最高——打错序的 tag 不会导致选错。
final class GitHubReleaseChecker implements UpdateChecker {
  GitHubReleaseChecker({
    Dio? dio,
    Uri? releasesUri,
    this.requestTimeout = const Duration(seconds: 15),
    this.userAgentPrefix = 'today_echo',
  }) : _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: requestTimeout,
               receiveTimeout: requestTimeout,
               validateStatus: (_) => true,
             ),
           ),
       _releasesUri =
           releasesUri ??
           Uri.https('api.github.com', '/repos/JieSmart/today_echo/releases', {'per_page': '20'}) {
    EchoLog.debug('更新', 'GitHub 版本检查器就绪：${_releasesUri.host}${_releasesUri.path}');
  }

  final Dio _dio;
  final Uri _releasesUri;
  final Duration requestTimeout;

  /// User-Agent 前缀；GitHub API 要求带 UA，实际请求为 `<prefix>/<当前版本>`。
  final String userAgentPrefix;

  @override
  Future<UpdateCheckResult> check({
    required String currentVersion,
    required UpdatePlatform platform,
    String? androidAbi,
  }) async {
    final watch = Stopwatch()..start();
    EchoLog.debug(
      '更新',
      '检查更新开始：当前 $currentVersion，平台 ${platform.name}'
          '${androidAbi == null ? '' : '，ABI $androidAbi'}',
    );
    final current = _parseVersion(currentVersion);
    if (current == null) {
      EchoLog.error('更新', '无法解析当前版本号：$currentVersion');
      throw UpdateException('无法解析当前版本号：$currentVersion');
    }

    final List<ReleaseInfo> releases;
    try {
      final response = await _dio.getUri<Object?>(
        _releasesUri,
        options: _requestOptions(currentVersion),
      );
      releases = _parseReleases(response);
    } on DioException catch (e) {
      EchoLog.error('更新', '检查更新请求失败（${e.type.name}）', e);
      throw _mapDioException(e);
    }
    EchoLog.debug('更新', 'GitHub 返回 ${releases.length} 个 release');

    ReleaseInfo? best;
    Version? bestVersion;
    for (final release in releases) {
      final version = _parseVersion(release.version);
      if (version == null) {
        EchoLog.debug('更新', '跳过无法解析的版本 tag：${release.tagName}');
        continue;
      }
      // 稳定版用户只收稳定版；预发布用户（如 0.4.0-alpha.x）可以收到
      // 预发布更新，否则 alpha 用户永远等不到下一个 alpha。
      if (!current.isPreRelease && version.isPreRelease) continue;
      if (bestVersion == null || version > bestVersion) {
        best = release;
        bestVersion = version;
      }
    }

    if (best == null || bestVersion == null || bestVersion <= current) {
      EchoLog.debug('更新', '已是最新版本（$currentVersion，耗时 ${watch.elapsedMilliseconds}ms）');
      return UpdateCheckResult.upToDate(currentVersion: currentVersion);
    }

    final asset = _pickAsset(best, platform, androidAbi);
    if (asset == null) {
      EchoLog.error('更新', '新版本 ${best.tagName} 未提供当前平台（${platform.name}）的安装包');
      throw UpdateException('新版本 ${best.tagName} 未提供当前平台的安装包', statusCode: null);
    }
    EchoLog.info(
      '更新',
      '发现新版本 ${best.tagName}（当前 $currentVersion，'
          '安装包 ${asset.name} ${(asset.size / 1e6).toStringAsFixed(1)} MB，'
          '耗时 ${watch.elapsedMilliseconds}ms）',
    );
    return UpdateCheckResult.available(currentVersion: currentVersion, latest: best, asset: asset);
  }

  @override
  Future<ReleaseInfo?> releaseForVersion(String version) async {
    final trimmed = version.trim();
    final tag = trimmed.startsWith('v') ? trimmed : 'v$trimmed';
    EchoLog.debug('更新', '查询指定版本的 release：$tag');
    final Response<Object?> response;
    try {
      response = await _dio.getUri<Object?>(
        _releaseTagUri(tag),
        options: _requestOptions(_stripV(trimmed)),
      );
    } on DioException catch (e) {
      EchoLog.error('更新', '查询 release $tag 请求失败（${e.type.name}）', e);
      throw _mapDioException(e);
    }

    final status = response.statusCode ?? 0;
    // 该版本还没发布（或 tag 不存在）：不是错误，返回 null 让调用方决定。
    if (status == 404) {
      EchoLog.debug('更新', 'release $tag 尚未发布（404）');
      return null;
    }
    if (status != 200) {
      final error = _httpError(response);
      EchoLog.error('更新', '查询 release $tag 失败：${error.message}');
      throw error;
    }

    final data = response.data;
    if (data is! Map) {
      EchoLog.error('更新', 'release $tag 返回不是 release 对象');
      throw const UpdateException('GitHub 返回了无法识别的响应（不是 release 对象）');
    }
    final release = _parseRelease(data);
    EchoLog.debug(
      '更新',
      'release $tag：${release == null ? '无 tag' : '${release.assets.length} 个资产'}',
    );
    return release;
  }

  Options _requestOptions(String version) => Options(
    headers: {
      'Accept': 'application/vnd.github+json',
      'X-GitHub-Api-Version': '2022-11-28',
      'User-Agent': '$userAgentPrefix/$version',
    },
  );

  /// 单条 release 端点：把列表地址的 `/releases` 换成 `/releases/tags/<tag>`，
  /// 且不带列表用的分页参数。测试注入的 releasesUri 因此同样生效。
  Uri _releaseTagUri(String tag) {
    final segments = List<String>.of(_releasesUri.pathSegments);
    if (segments.isNotEmpty && segments.last == 'releases') {
      segments.removeLast();
    }
    return Uri(
      scheme: _releasesUri.scheme,
      userInfo: _releasesUri.userInfo,
      host: _releasesUri.host,
      port: _releasesUri.hasPort ? _releasesUri.port : null,
      pathSegments: [...segments, 'releases', 'tags', tag],
    );
  }

  List<ReleaseInfo> _parseReleases(Response<Object?> response) {
    final status = response.statusCode ?? 0;
    if (status != 200) {
      final error = _httpError(response);
      EchoLog.error('更新', 'GitHub release 列表请求失败：${error.message}');
      throw error;
    }

    final data = response.data;
    if (data is! List) {
      EchoLog.error('更新', 'GitHub release 列表响应不是数组');
      throw const UpdateException('GitHub 返回了无法识别的响应（不是 release 列表）');
    }

    final releases = <ReleaseInfo>[];
    var skipped = 0;
    for (final item in data) {
      if (item is! Map) {
        skipped++;
        continue;
      }
      if (item['draft'] == true) {
        skipped++;
        continue;
      }
      final release = _parseRelease(item);
      if (release != null) {
        releases.add(release);
      } else {
        skipped++;
      }
    }
    if (skipped > 0) {
      EchoLog.debug('更新', 'release 列表跳过 $skipped 条（草稿 / 缺 tag / 非对象）');
    }
    return releases;
  }

  /// 单条 release JSON → [ReleaseInfo]；缺 tag 的条目返回 null。
  ReleaseInfo? _parseRelease(Map<dynamic, dynamic> item) {
    final tag = item['tag_name'];
    if (tag is! String || tag.isEmpty) return null;
    return ReleaseInfo(
      tagName: tag,
      version: _stripV(tag),
      notes: item['body'] is String ? item['body'] as String : '',
      publishedAt:
          DateTime.tryParse(item['published_at'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      prerelease: item['prerelease'] == true,
      assets: _parseAssets(item['assets']),
    );
  }

  List<ReleaseAsset> _parseAssets(Object? raw) {
    if (raw is! List) return const [];
    final assets = <ReleaseAsset>[];
    for (final item in raw) {
      if (item is! Map) continue;
      final name = item['name'];
      final url = item['browser_download_url'];
      if (name is! String || name.isEmpty || url is! String || url.isEmpty) {
        continue;
      }
      assets.add(
        ReleaseAsset(
          name: name,
          url: Uri.parse(url),
          size: item['size'] is int ? item['size'] as int : 0,
        ),
      );
    }
    return assets;
  }

  /// 按平台与设备 ABI 选安装包。
  ///
  /// Android split APK 的 versionCode 带 ABI 偏移（arm64 = 2000+base），
  /// 与 universal 包（base）互装会被系统判为降级，所以优先选与设备 ABI
  /// 匹配的 split 包，匹配不到才回落到 universal。
  ReleaseAsset? _pickAsset(ReleaseInfo release, UpdatePlatform platform, String? androidAbi) {
    switch (platform) {
      case UpdatePlatform.macOS:
        return _findAsset(release, '-macos.dmg');
      case UpdatePlatform.android:
        final wantsArm64 = androidAbi?.contains('arm64') ?? false;
        final arm64 = _findAsset(release, '-android-arm64.apk');
        final universal = _findAsset(release, '-android-universal.apk');
        return wantsArm64 ? (arm64 ?? universal) : (universal ?? arm64);
    }
  }

  ReleaseAsset? _findAsset(ReleaseInfo release, String suffix) {
    for (final asset in release.assets) {
      if (asset.name.endsWith(suffix)) return asset;
    }
    return null;
  }

  UpdateException _httpError(Response<Object?> response) {
    final code = response.statusCode ?? 0;
    if (code == 403 && response.headers.value('x-ratelimit-remaining') == '0') {
      return const UpdateException('GitHub 请求过于频繁（匿名限流），请稍后再试', statusCode: 403);
    }
    if (code == 404) {
      return const UpdateException('找不到发布仓库（GitHub 404）', statusCode: 404);
    }
    return UpdateException('GitHub 返回 HTTP $code', statusCode: code);
  }

  UpdateException _mapDioException(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return const UpdateException('连接 GitHub 超时，请检查网络');
      case DioExceptionType.connectionError:
        return const UpdateException('无法连接 GitHub，请检查网络或代理');
      default:
        final detail = '${e.message ?? ''} ${e.error ?? ''}';
        if (detail.contains('Connection') ||
            detail.contains('SocketException') ||
            detail.contains('ClientException')) {
          return const UpdateException('无法连接 GitHub，请检查网络或代理');
        }
        return UpdateException('检查更新失败：${e.message ?? e.type.name}');
    }
  }

  static Version? _parseVersion(String raw) {
    try {
      return Version.parse(_stripV(raw.trim()));
    } on FormatException {
      return null;
    }
  }

  static String _stripV(String tag) => tag.startsWith('v') ? tag.substring(1) : tag;
}
