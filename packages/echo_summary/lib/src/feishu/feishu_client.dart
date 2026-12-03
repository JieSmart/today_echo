/// 飞书开放平台客户端：租户令牌、云文档创建、写块、加协作者、发消息。
///
/// 使用 dio 直连开放平台 HTTP API（无官方 Dart SDK）：
/// - 租户令牌 `POST /open-apis/auth/v3/tenant_access_token/internal`，缓存至过期前 5 分钟；
/// - 创建文档 `POST /open-apis/docx/v1/documents`；
/// - 写入子块 `POST /open-apis/docx/v1/documents/:document_id/blocks/:block_id/children`，单次最多 50 块；
/// - 加协作者 `POST /open-apis/drive/v1/permissions/:token/members?type=docx`；
/// - 发消息 `POST /open-apis/im/v1/messages?receive_id_type=...`（post 富文本）。
library;

import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:echo_core/echo_core.dart' show EchoLog;

import '../summary_exceptions.dart';

/// 飞书链路的日志标签。
const _logTag = '飞书';

/// 飞书开放平台 API 客户端。
class FeishuClient {
  FeishuClient({
    required this.appId,
    required this.appSecret,
    this.baseUrl = 'https://open.feishu.cn',
    this.requestTimeout = const Duration(seconds: 30),
    Dio? dio,
    DateTime Function()? nowFn,
  }) : _dio =
           dio ??
           Dio(
             BaseOptions(
               baseUrl: baseUrl,
               connectTimeout: requestTimeout,
               receiveTimeout: requestTimeout,
             ),
           ),
       _nowFn = nowFn ?? DateTime.now;

  /// 应用 App ID。
  final String appId;

  /// 应用 App Secret。
  final String appSecret;

  /// 开放平台地址，默认 https://open.feishu.cn。
  final String baseUrl;

  /// 单次请求超时。
  final Duration requestTimeout;

  final Dio _dio;

  final DateTime Function() _nowFn;

  String? _cachedToken;
  DateTime? _tokenValidUntil;

  /// 单次写入子块的数量上限（飞书接口限制）。
  static const int maxBlocksPerRequest = 50;

  /// 获取（或复用缓存的）租户访问令牌。
  Future<String> tenantAccessToken() async {
    final now = _nowFn();
    final cached = _cachedToken;
    final validUntil = _tokenValidUntil;
    // 提前 5 分钟刷新，避免边界过期。
    if (cached != null && validUntil != null && now.isBefore(validUntil)) {
      EchoLog.debug(_logTag, '复用缓存的租户令牌（至 ${validUntil.toIso8601String()}）');
      return cached;
    }
    final watch = Stopwatch()..start();
    final Response<Map<String, dynamic>> response;
    try {
      response = await _dio.post<Map<String, dynamic>>(
        '/open-apis/auth/v3/tenant_access_token/internal',
        data: {'app_id': appId, 'app_secret': appSecret},
      );
    } on DioException catch (error) {
      EchoLog.error(_logTag, '获取飞书租户令牌失败（${_dioErrorMessage(error)}）', error);
      throw FeishuApiException(
        code: -1,
        message: '获取租户令牌失败：${_dioErrorMessage(error)}，请检查 App ID / App Secret 与网络',
        cause: error,
      );
    }
    final body = response.data ?? const <String, dynamic>{};
    final code = (body['code'] as num?)?.toInt() ?? -1;
    if (code != 0) {
      EchoLog.error(_logTag, '获取飞书租户令牌失败：业务码 $code');
      throw FeishuApiException(
        code: code,
        message: '获取租户令牌失败：${body['msg'] ?? '未知错误'}，请检查 App ID / App Secret',
      );
    }
    final token = body['tenant_access_token'] as String?;
    final expireSeconds = (body['expire'] as num?)?.toInt() ?? 0;
    if (token == null || token.isEmpty || expireSeconds <= 300) {
      EchoLog.error(_logTag, '飞书租户令牌响应格式异常（expire=$expireSeconds）');
      throw FeishuApiException(code: code, message: '租户令牌响应格式异常（expire=$expireSeconds）');
    }
    _cachedToken = token;
    _tokenValidUntil = now.add(Duration(seconds: expireSeconds - 300));
    EchoLog.debug(_logTag, '飞书租户令牌已获取（有效期 ${expireSeconds}s，${watch.elapsedMilliseconds}ms）');
    return token;
  }

  /// 清空令牌缓存（测试用）。
  void clearTokenCache() {
    EchoLog.debug(_logTag, '清空飞书租户令牌缓存');
    _cachedToken = null;
    _tokenValidUntil = null;
  }

  /// 创建一篇云文档，返回 document_id。
  Future<String> createDocument({required String title}) async {
    final watch = Stopwatch()..start();
    final token = await tenantAccessToken();
    final body = await _postWithAuth(
      path: '/open-apis/docx/v1/documents',
      token: token,
      data: {'title': title},
      what: '创建云文档',
    );
    final document = body['document'];
    final documentId = document is Map<String, dynamic> ? document['document_id'] as String? : null;
    if (documentId == null || documentId.isEmpty) {
      EchoLog.error(_logTag, '创建云文档响应缺少 document_id');
      throw FeishuApiException(code: 0, message: '创建云文档响应缺少 document_id');
    }
    EchoLog.debug(
      _logTag,
      '云文档已创建：$documentId（标题 ${title.length} 字，'
      '${watch.elapsedMilliseconds}ms）',
    );
    return documentId;
  }

  /// 向文档写入 blocks；超过 [maxBlocksPerRequest] 自动分批（追加到页面末尾）。
  ///
  /// 返回每批响应的 data。
  Future<List<Map<String, dynamic>>> createBlocks({
    required String documentId,
    required List<Map<String, dynamic>> blocks,
  }) async {
    final token = await tenantAccessToken();
    final results = <Map<String, dynamic>>[];
    final batchCount = (blocks.length / maxBlocksPerRequest).ceil();
    EchoLog.debug(_logTag, '写入飞书文档内容：${blocks.length} 块，分 $batchCount 批');
    for (var start = 0; start < blocks.length; start += maxBlocksPerRequest) {
      final batch = blocks.sublist(
        start,
        start + maxBlocksPerRequest > blocks.length ? blocks.length : start + maxBlocksPerRequest,
      );
      // block_id 用 document_id 表示文档根页面，index=-1 追加到末尾。
      final data = await _postWithAuth(
        path: '/open-apis/docx/v1/documents/$documentId/blocks/$documentId/children',
        token: token,
        data: {'index': -1, 'children': batch},
        what: '写入文档内容（第 ${results.length + 1} 批，${batch.length} 块）',
      );
      results.add(data);
    }
    EchoLog.debug(_logTag, '飞书文档内容写入完成：${results.length} 批');
    return results;
  }

  /// 给文档添加协作者。[memberType] 取 openid / userid / unionid / email / openchat 等；
  /// [perm] 取 view / edit / full_access。
  Future<void> addPermissionMember({
    required String token,
    required String memberType,
    required String memberId,
    String perm = 'edit',
  }) async {
    await _postWithAuth(
      path: '/open-apis/drive/v1/permissions/$token/members',
      token: token,
      queryParameters: {'type': 'docx'},
      data: {'member_type': memberType, 'member_id': memberId, 'perm': perm},
      what: '给接收人添加文档权限',
    );
    EchoLog.debug(_logTag, '飞书文档权限已添加（$memberType，$perm）');
  }

  /// 给接收人发送一条 post 富文本消息：标题 + 概览 + 文档链接。
  Future<void> sendMessage({
    required String receiveId,
    required String receiveIdType,
    required String title,
    required String overview,
    required String documentUrl,
  }) async {
    final token = await tenantAccessToken();
    final content = <String, dynamic>{
      'zh_cn': <String, dynamic>{
        'title': title,
        'content': <List<Map<String, dynamic>>>[
          <Map<String, dynamic>>[
            {'tag': 'text', 'text': overview},
            {'tag': 'a', 'text': '查看今日总结文档', 'href': documentUrl},
          ],
        ],
      },
    };
    await _postWithAuth(
      path: '/open-apis/im/v1/messages',
      token: token,
      queryParameters: {'receive_id_type': receiveIdType},
      data: {'receive_id': receiveId, 'msg_type': 'post', 'content': jsonEncode(content)},
      what: '发送总结消息',
    );
    EchoLog.debug(_logTag, '飞书总结消息已发送（接收类型 $receiveIdType）');
  }

  /// 统一 POST：带 Bearer 令牌、校验飞书业务错误码、返回 data。
  Future<Map<String, dynamic>> _postWithAuth({
    required String path,
    required String token,
    required Map<String, dynamic> data,
    required String what,
    Map<String, dynamic>? queryParameters,
  }) async {
    final watch = Stopwatch()..start();
    final Response<Map<String, dynamic>> response;
    try {
      response = await _dio.post<Map<String, dynamic>>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
    } on DioException catch (error) {
      EchoLog.error(_logTag, '$what失败（${_dioErrorMessage(error)}）', error);
      throw FeishuPublishException(step: what, message: _dioErrorMessage(error), cause: error);
    }
    final body = response.data ?? const <String, dynamic>{};
    final code = (body['code'] as num?)?.toInt() ?? -1;
    if (code != 0) {
      EchoLog.error(_logTag, '$what失败：飞书错误码 $code');
      throw FeishuPublishException(step: what, message: '${body['msg'] ?? '未知错误'}（飞书错误码 $code）');
    }
    EchoLog.debug(_logTag, '$what成功（${watch.elapsedMilliseconds}ms）');
    final result = body['data'];
    return result is Map<String, dynamic> ? result : const <String, dynamic>{};
  }

  static String _dioErrorMessage(DioException error) {
    return switch (error.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout => '请求飞书超时',
      DioExceptionType.connectionError => '无法连接飞书服务，请检查网络',
      _ => 'HTTP ${error.response?.statusCode ?? '错误'}',
    };
  }
}
