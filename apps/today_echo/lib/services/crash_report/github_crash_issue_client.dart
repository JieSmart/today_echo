/// GitHub 创建 issue：有 `report.json` token 时直接上报，失败由调用方降级。
///
/// token 只出现在请求头，绝不进日志/崩溃报告；网络用仓库已有的 dio。
library;

import 'package:dio/dio.dart';
import 'package:echo_core/echo_core.dart';

/// 创建 issue 的客户端契约（测试注入 fake）。
abstract interface class CrashIssueClient {
  /// 返回创建后的 issue 网页地址。
  Future<Uri> createIssue({required String token, required String title, required String body});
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
  }) : _dio =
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

  @override
  Future<Uri> createIssue({
    required String token,
    required String title,
    required String body,
  }) async {
    try {
      final response = await _dio.postUri<Object?>(
        Uri.https('api.github.com', '/repos/${AppIdentity.githubRepository}/issues'),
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
      return Uri.parse(htmlUrl);
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  CrashIssueException _httpError(Response<Object?> response) {
    final code = response.statusCode ?? 0;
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
