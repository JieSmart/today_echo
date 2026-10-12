/// FeishuClient 测试：令牌缓存与刷新、文档创建、分批写块、加权限、发消息与错误码。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:echo_summary/src/feishu/feishu_client.dart';
import 'package:echo_summary/src/summary_exceptions.dart';
import 'package:test/test.dart';

/// 记录请求、按路径返回预置响应的假 dio 适配器。
class FakeFeishuAdapter implements HttpClientAdapter {
  FakeFeishuAdapter(this._handler);

  final ResponseBody Function(RecordedFeishuRequest request) _handler;

  final List<RecordedFeishuRequest> requests = [];

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final bodyBytes = <int>[];
    await requestStream?.forEach(bodyBytes.addAll);
    final recorded = RecordedFeishuRequest(
      method: options.method,
      uri: options.uri,
      headers: Map<String, String>.from(options.headers.cast<String, String>()),
      body: bodyBytes.isEmpty ? null : utf8.decode(bodyBytes),
    );
    requests.add(recorded);
    return _handler(recorded);
  }
}

/// 一次被捕获的请求。
class RecordedFeishuRequest {
  const RecordedFeishuRequest({
    required this.method,
    required this.uri,
    required this.headers,
    this.body,
  });

  final String method;
  final Uri uri;
  final Map<String, String> headers;
  final String? body;

  Map<String, dynamic> get jsonBody =>
      body == null ? <String, dynamic>{} : jsonDecode(body!) as Map<String, dynamic>;
}

ResponseBody feishuOk(Map<String, dynamic> data) => ResponseBody.fromString(
  jsonEncode({'code': 0, 'msg': 'success', 'data': data}),
  200,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

ResponseBody feishuErr(int code, String msg) => ResponseBody.fromString(
  jsonEncode({'code': code, 'msg': msg}),
  200,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

/// 成功的租户令牌响应。
ResponseBody tokenOk(String token, {int expire = 7200}) => ResponseBody.fromString(
  jsonEncode({'code': 0, 'msg': 'ok', 'tenant_access_token': token, 'expire': expire}),
  200,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

/// 失败的租户令牌响应。
ResponseBody tokenErr(int code, String msg) => ResponseBody.fromString(
  jsonEncode({'code': code, 'msg': msg}),
  200,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

FeishuClient makeClient(FakeFeishuAdapter adapter, {DateTime Function()? nowFn}) => FeishuClient(
  appId: 'cli_test',
  appSecret: 'secret',
  dio: Dio()..httpClientAdapter = adapter,
  nowFn: nowFn,
);

void main() {
  group('租户令牌', () {
    test('先获取令牌，业务请求带上 Bearer 头', () async {
      final adapter = FakeFeishuAdapter((request) {
        if (request.uri.path.endsWith('tenant_access_token/internal')) {
          return tokenOk('t-1');
        }
        return feishuOk({
          'document': {'document_id': 'doc1', 'revision_id': 1},
        });
      });
      final client = makeClient(adapter);

      final documentId = await client.createDocument(title: '今日总结');
      expect(documentId, 'doc1');

      final tokenRequests = adapter.requests
          .where((r) => r.uri.path.endsWith('tenant_access_token/internal'))
          .toList();
      expect(tokenRequests, hasLength(1));
      expect(tokenRequests.single.jsonBody['app_id'], 'cli_test');
      expect(tokenRequests.single.jsonBody['app_secret'], 'secret');
      expect(tokenRequests.single.headers, isNot(contains('Authorization')));

      final docRequest = adapter.requests.last;
      expect(docRequest.uri.path, '/open-apis/docx/v1/documents');
      expect(docRequest.headers['Authorization'], 'Bearer t-1');
      expect(docRequest.jsonBody['title'], '今日总结');
    });

    test('令牌在有效期内复用缓存', () async {
      var tokenCalls = 0;
      final adapter = FakeFeishuAdapter((request) {
        if (request.uri.path.endsWith('tenant_access_token/internal')) {
          tokenCalls++;
          return tokenOk('t-1');
        }
        return feishuOk({
          'document': {'document_id': 'doc1'},
        });
      });
      final client = makeClient(adapter);

      await client.createDocument(title: 'a');
      await client.createDocument(title: 'b');
      expect(tokenCalls, 1);
    });

    test('令牌临近过期（<5 分钟）时刷新', () async {
      var clock = DateTime(2026, 10, 12, 9);
      var tokenCalls = 0;
      final adapter = FakeFeishuAdapter((request) {
        if (request.uri.path.endsWith('tenant_access_token/internal')) {
          tokenCalls++;
          // 有效期仅 700 秒：缓存 400 秒后即进入刷新窗口。
          return tokenOk('t-$tokenCalls', expire: 700);
        }
        return feishuOk({
          'document': {'document_id': 'doc1'},
        });
      });
      final client = makeClient(adapter, nowFn: () => clock);

      await client.createDocument(title: 'a');
      clock = clock.add(const Duration(minutes: 7));
      await client.createDocument(title: 'b');

      expect(tokenCalls, 2);
      expect(adapter.requests.last.headers['Authorization'], 'Bearer t-2');
    });

    test('获取令牌业务失败时抛出 FeishuApiException', () async {
      final adapter = FakeFeishuAdapter((_) => tokenErr(99991663, 'app secret 无效'));
      final client = makeClient(adapter);

      await expectLater(
        client.tenantAccessToken(),
        throwsA(
          isA<FeishuApiException>()
              .having((e) => e.code, 'code', 99991663)
              .having((e) => e.message, 'message', contains('app secret 无效')),
        ),
      );
    });
  });

  group('写入子块分批', () {
    test('超过 50 块自动分批且追加到文档根', () async {
      final blockBatches = <List<dynamic>>[];
      final adapter = FakeFeishuAdapter((request) {
        final path = request.uri.path;
        if (path.endsWith('tenant_access_token/internal')) {
          return tokenOk('t-1');
        }
        if (path.contains('/blocks/')) {
          blockBatches.add(request.jsonBody['children'] as List<dynamic>);
          expect(request.jsonBody['index'], -1);
          expect(request.uri.path, '/open-apis/docx/v1/documents/doc1/blocks/doc1/children');
          return feishuOk({'children': request.jsonBody['children']});
        }
        if (path == '/open-apis/docx/v1/documents') {
          return feishuOk({
            'document': {'document_id': 'doc1'},
          });
        }
        throw StateError('unexpected path: $path');
      });
      final client = makeClient(adapter);

      final blocks = [
        for (var i = 0; i < 120; i++)
          <String, dynamic>{
            'block_type': 2,
            'text': <String, dynamic>{
              'elements': <Map<String, dynamic>>[],
              'style': <String, dynamic>{},
            },
          },
      ];
      final results = await client.createBlocks(documentId: 'doc1', blocks: blocks);

      expect(results, hasLength(3));
      expect(blockBatches.map((b) => b.length).toList(), [50, 50, 20]);
    });

    test('空块列表不发起请求', () async {
      final adapter = FakeFeishuAdapter((request) {
        if (request.uri.path.endsWith('tenant_access_token/internal')) {
          return tokenOk('t-1');
        }
        throw StateError('unexpected path: ${request.uri.path}');
      });
      final client = makeClient(adapter);
      final results = await client.createBlocks(documentId: 'doc1', blocks: const []);
      expect(results, isEmpty);
      expect(adapter.requests.where((r) => r.uri.path.contains('/blocks/')), isEmpty);
    });
  });

  group('加权限与发消息', () {
    late FakeFeishuAdapter adapter;
    late FeishuClient client;

    setUp(() {
      adapter = FakeFeishuAdapter((request) {
        final path = request.uri.path;
        if (path.endsWith('tenant_access_token/internal')) {
          return tokenOk('t-1');
        }
        return feishuOk({});
      });
      client = makeClient(adapter);
    });

    test('addPermissionMember 请求 type=docx 与成员参数', () async {
      await client.addPermissionMember(
        token: 'doc123',
        memberType: 'openid',
        memberId: 'ou_abc',
        perm: 'edit',
      );

      final request = adapter.requests.last;
      expect(request.uri.path, '/open-apis/drive/v1/permissions/doc123/members');
      expect(request.uri.queryParameters['type'], 'docx');
      expect(request.jsonBody['member_type'], 'openid');
      expect(request.jsonBody['member_id'], 'ou_abc');
      expect(request.jsonBody['perm'], 'edit');
    });

    test('sendMessage 使用 post 富文本，content 为 JSON 字符串', () async {
      await client.sendMessage(
        receiveId: 'ou_abc',
        receiveIdType: 'open_id',
        title: '今日总结',
        overview: '今天开了三个会。',
        documentUrl: 'https://feishu.cn/docx/doc123',
      );

      final request = adapter.requests.last;
      expect(request.uri.path, '/open-apis/im/v1/messages');
      expect(request.uri.queryParameters['receive_id_type'], 'open_id');
      expect(request.jsonBody['receive_id'], 'ou_abc');
      expect(request.jsonBody['msg_type'], 'post');
      final content = jsonDecode(request.jsonBody['content'] as String) as Map<String, dynamic>;
      final zhCn = content['zh_cn'] as Map<String, dynamic>;
      expect(zhCn['title'], '今日总结');
      final paragraph = ((zhCn['content'] as List).first as List).cast<Map<String, dynamic>>();
      expect(paragraph[0]['tag'], 'text');
      expect(paragraph[0]['text'], '今天开了三个会。');
      expect(paragraph[1]['tag'], 'a');
      expect(paragraph[1]['href'], 'https://feishu.cn/docx/doc123');
    });

    test('业务错误码非 0 时抛出带步骤的异常', () async {
      final failing = FakeFeishuAdapter((request) {
        final path = request.uri.path;
        if (path.endsWith('tenant_access_token/internal')) {
          return tokenOk('t-1');
        }
        return feishuErr(131006, '没有文档权限');
      });
      final errorClient = makeClient(failing);

      await expectLater(
        errorClient.createDocument(title: 'x'),
        throwsA(
          isA<FeishuPublishException>()
              .having((e) => e.step, 'step', '创建云文档')
              .having((e) => e.message, 'message', contains('131006')),
        ),
      );
    });

    test('连接失败时错误信息可读', () async {
      final failing = FakeFeishuAdapter((request) {
        throw DioException.connectionError(
          requestOptions: RequestOptions(path: request.uri.toString()),
          reason: 'refused',
        );
      });
      final errorClient = makeClient(failing);

      await expectLater(
        errorClient.tenantAccessToken(),
        throwsA(
          isA<FeishuApiException>().having((e) => e.message, 'message', contains('无法连接飞书服务')),
        ),
      );
    });
  });
}
