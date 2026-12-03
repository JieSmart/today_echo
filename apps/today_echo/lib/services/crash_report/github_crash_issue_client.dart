/// GitHub 创建 issue：有 `report.json` token 时直接上报，失败由调用方降级。
///
/// token 只出现在请求头，绝不进日志/崩溃报告；网络用仓库已有的 dio。
library;

import 'dart:io';

import 'package:dio/dio.dart';
import 'package:echo_core/echo_core.dart';

/// 创建 issue 的客户端契约（测试注入 fake）。
abstract interface class CrashIssueClient {
  /// 返回创建后的 issue 网页地址。
  Future<Uri> createIssue({required String token, required String title, required String body});

  /// 把崩溃 zip 传到固定 release 的附件区，返回下载地址。
  Future<Uri> uploadArchive({required String token, required File archive, required String name});
}

final class CrashIssueException implements Exception {
  const CrashIssueException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() =>
      'CrashIssueException($message${statusCode == null ? '' : ', HTTP $statusCode'})';
}

final class GitHubCrashIssueClient implements CrashIssueClient {
  GitHubCrashIssueClient({
    Dio? dio,
    this.requestTimeout = const Duration(seconds: 15),
    this.userAgent = 'today_echo-crash-report',
    Uri? apiBase,
    Uri? uploadBase,
  }) : apiBase = apiBase ?? Uri.https('api.github.com', ''),
       uploadBase = uploadBase ?? Uri.https('uploads.github.com', ''),
       _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: requestTimeout,
               receiveTimeout: requestTimeout,
               validateStatus: (_) => true,
               headers: {
                 'Accept': 'application/vnd.github+json',
                 'X-GitHub-Api-Version': '2022-11-28',
                 'User-Agent': userAgent,
               },
             ),
           );

  final Dio _dio;
  final Duration requestTimeout;
  final String userAgent;

  /// GitHub API 根地址（测试注入本地 HttpServer；生产为 api.github.com）。
  final Uri apiBase;

  /// 附件上传根地址（生产为 uploads.github.com）。
  final Uri uploadBase;

  Uri _api(String path, [Map<String, String>? query]) =>
      apiBase.replace(path: path, queryParameters: query);

  @override
  Future<Uri> createIssue({
    required String token,
    required String title,
    required String body,
  }) async {
    final watch = Stopwatch()..start();
    EchoLog.verbose(EchoTag.diagnostics, '创建 GitHub 崩溃工单（仓库 ${AppIdentity.githubRepository}）');
    try {
      final response = await _dio.postUri<Object?>(
        _api('/repos/${AppIdentity.githubRepository}/issues'),
        data: {'title': title, 'body': body},
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      final status = response.statusCode ?? 0;
      if (status != 201) throw _httpError(response);
      final data = response.data;
      if (data is! Map) throw const CrashIssueException('GitHub 返回了无法识别的响应');
      final htmlUrl = data['html_url'];
      if (htmlUrl is! String || htmlUrl.isEmpty) {
        throw const CrashIssueException('GitHub 未返回 issue 链接');
      }
      EchoLog.debug(EchoTag.diagnostics, 'GitHub 工单创建成功（HTTP 201，${watch.elapsedMilliseconds}ms）');
      return Uri.parse(htmlUrl);
    } on DioException catch (e) {
      EchoLog.warning(EchoTag.diagnostics, '创建 GitHub 工单网络失败（${e.type.name}）');
      throw _mapDioException(e);
    }
  }

  @override
  Future<Uri> uploadArchive({
    required String token,
    required File archive,
    required String name,
  }) async {
    final watch = Stopwatch()..start();
    final releaseId = await _ensureCrashRelease(token);
    final bytes = await archive.readAsBytes();
    EchoLog.info(EchoTag.diagnostics, '上传崩溃诊断包到 GitHub release（$name，${bytes.length} 字节）');
    try {
      final response = await _dio.postUri<Object?>(
        uploadBase.replace(
          path: '/repos/${AppIdentity.githubRepository}/releases/$releaseId/assets',
          queryParameters: {'name': name},
        ),
        data: Stream<List<int>>.fromIterable([bytes]),
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/zip',
            'Content-Length': bytes.length,
          },
        ),
      );
      final status = response.statusCode ?? 0;
      if (status != 201) throw _httpError(response);
      final data = response.data;
      if (data is! Map) throw const CrashIssueException('GitHub 返回了无法识别的附件响应');
      final url = data['browser_download_url'];
      if (url is! String || url.isEmpty) {
        throw const CrashIssueException('GitHub 未返回附件下载地址');
      }
      EchoLog.debug(
        EchoTag.diagnostics,
        '诊断包上传成功（${bytes.length} 字节，${watch.elapsedMilliseconds}ms）',
      );
      return Uri.parse(url);
    } on DioException catch (e) {
      EchoLog.warning(EchoTag.diagnostics, '上传崩溃诊断包网络失败（${e.type.name}，已传 ${bytes.length} 字节）');
      throw _mapDioException(e);
    }
  }

  Future<int> _ensureCrashRelease(String token) async {
    const tag = 'crash-reports';
    final existing = await _dio.getUri<Object?>(
      _api('/repos/${AppIdentity.githubRepository}/releases/tags/$tag'),
      options: Options(headers: {'Authorization': 'Bearer $token'}),
    );
    if (existing.statusCode == 200) {
      final data = existing.data;
      if (data is Map && data['id'] is int) {
        EchoLog.debug(EchoTag.diagnostics, '复用已有的崩溃附件 release');
        return data['id'] as int;
      }
      throw const CrashIssueException('GitHub 附件 release 响应异常');
    }
    if (existing.statusCode != 404) throw _httpError(existing);
    EchoLog.debug(EchoTag.diagnostics, '创建崩溃附件 release');
    final created = await _dio.postUri<Object?>(
      _api('/repos/${AppIdentity.githubRepository}/releases'),
      data: {
        'tag_name': tag,
        'name': 'Crash reports',
        'body': '今日回响崩溃诊断包（自动上传）。',
        'prerelease': true,
      },
      options: Options(headers: {'Authorization': 'Bearer $token'}),
    );
    final status = created.statusCode ?? 0;
    if (status != 201) throw _httpError(created);
    final data = created.data;
    if (data is! Map || data['id'] is! int) {
      throw const CrashIssueException('GitHub 创建附件 release 失败');
    }
    EchoLog.debug(EchoTag.diagnostics, '崩溃附件 release 已创建');
    return data['id'] as int;
  }

  CrashIssueException _httpError(Response<Object?> response) {
    final code = response.statusCode ?? 0;
    EchoLog.warning(EchoTag.diagnostics, 'GitHub 返回 HTTP $code');
    switch (code) {
      case 401:
        return const CrashIssueException('GitHub token 无效或已过期', statusCode: 401);
      case 403:
        return const CrashIssueException('GitHub token 没有创建 issue 的权限', statusCode: 403);
      case 404:
        return const CrashIssueException('找不到上报仓库（GitHub 404）', statusCode: 404);
      case 422:
        return const CrashIssueException('GitHub 拒绝了工单内容（可能标题/正文为空）', statusCode: 422);
      default:
        return CrashIssueException('GitHub 返回 HTTP $code', statusCode: code);
    }
  }

  CrashIssueException _mapDioException(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return const CrashIssueException('连接 GitHub 超时');
      case DioExceptionType.connectionError:
        return const CrashIssueException('无法连接 GitHub');
      default:
        return CrashIssueException('创建 issue 失败：${e.message ?? e.type.name}');
    }
  }
}
