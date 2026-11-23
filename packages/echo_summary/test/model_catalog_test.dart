/// LlmModelCatalog 测试：双协议的请求头与端点、模型列表解析、
/// 连接测试请求体、失败映射（HTTP 错误 / 超时 / 连接失败）。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart' as dio;
import 'package:echo_core/echo_core.dart';
import 'package:echo_summary/src/llm/model_catalog.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

http.Response jsonResponse(Object body, {int status = 200}) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

void main() {
  LlmModelCatalog makeCatalog(http.Client client) {
    final dioImpl = dio.Dio(dio.BaseOptions(validateStatus: (_) => true));
    dioImpl.httpClientAdapter = _DioHttpClient(client);
    return LlmModelCatalog(dio: dioImpl);
  }

  group('fetchModels', () {
    test('OpenAI 协议：GET /v1/models + Bearer 头；解析 data[].id', () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        return jsonResponse({
          'object': 'list',
          'data': [
            {'id': 'glm-4.7', 'object': 'model'},
            {'id': 'glm-4.7-flash', 'object': 'model'},
          ],
        });
      });
      final catalog = makeCatalog(client);
      final models = await catalog.fetchModels(
        baseUrl: 'https://llm.example.com',
        apiKey: 'test-key',
        protocol: LlmProtocol.openaiCompatible,
      );

      expect(models.map((m) => m.id), ['glm-4.7', 'glm-4.7-flash']);
      // displayName 填 id，contextLength/reasoningNote 留空。
      expect(models.first.displayName, 'glm-4.7');
      expect(models.first.contextLength, isNull);
      expect(models.first.reasoningNote, isNull);
      final request = requests.single;
      expect(request.method, 'GET');
      expect(request.url.toString(), 'https://llm.example.com/v1/models');
      expect(request.headers['authorization'], 'Bearer test-key');
      expect(request.headers.containsKey('x-api-key'), isFalse);
    });

    test('Anthropic 协议：x-api-key + anthropic-version 头', () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        return jsonResponse({
          'data': [
            {'id': 'claude-sonnet-4-5'},
          ],
        });
      });
      final catalog = makeCatalog(client);
      final models = await catalog.fetchModels(
        baseUrl: 'https://api.anthropic.com/v1',
        apiKey: 'test-key',
        protocol: LlmProtocol.anthropic,
      );

      expect(models.map((m) => m.id), ['claude-sonnet-4-5']);
      final request = requests.single;
      expect(request.url.toString(), 'https://api.anthropic.com/v1/models');
      expect(request.headers['x-api-key'], 'test-key');
      expect(request.headers['anthropic-version'], '2023-06-01');
    });

    test('HTTP 401 → LlmConnectionException 带 statusCode', () async {
      final client = MockClient(
        (_) async => jsonResponse({
          'error': {'message': 'invalid x-api-key'},
        }, status: 401),
      );
      final catalog = makeCatalog(client);
      await expectLater(
        catalog.fetchModels(
          baseUrl: 'https://llm.example.com',
          apiKey: 'bad',
          protocol: LlmProtocol.anthropic,
        ),
        throwsA(
          isA<LlmConnectionException>()
              .having((e) => e.statusCode, 'statusCode', 401)
              .having((e) => e.message, 'message', contains('invalid x-api-key')),
        ),
      );
    });

    test('响应不是模型清单（HTML）→ LlmConnectionException 提示 baseUrl', () async {
      final client = MockClient((_) async => http.Response('<!doctype html><html></html>', 200));
      final catalog = makeCatalog(client);
      await expectLater(
        catalog.fetchModels(
          baseUrl: 'https://llm.example.com',
          apiKey: 'k',
          protocol: LlmProtocol.openaiCompatible,
        ),
        throwsA(
          isA<LlmConnectionException>().having((e) => e.message, 'message', contains('baseUrl')),
        ),
      );
    });

    test('连接失败（DNS/网络）→ LlmConnectionException 无 statusCode', () async {
      final client = MockClient((_) async => throw http.ClientException('refused'));
      final catalog = makeCatalog(client);
      await expectLater(
        catalog.fetchModels(
          baseUrl: 'https://llm.example.com',
          apiKey: 'k',
          protocol: LlmProtocol.openaiCompatible,
        ),
        throwsA(
          isA<LlmConnectionException>()
              .having((e) => e.statusCode, 'statusCode', isNull)
              .having((e) => e.message, 'message', contains('连接')),
        ),
      );
    });
  });

  group('testConnection', () {
    test('Anthropic：POST /v1/messages 最小请求（max_tokens 8、单条 user）', () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        return jsonResponse({
          'id': 'msg_1',
          'type': 'message',
          'content': [
            {'type': 'text', 'text': 'pong'},
          ],
        });
      });
      final catalog = makeCatalog(client);
      await catalog.testConnection(
        baseUrl: 'https://llm.example.com',
        apiKey: 'test-key',
        protocol: LlmProtocol.anthropic,
        modelId: 'glm-4.7',
      );

      final request = requests.single;
      expect(request.method, 'POST');
      expect(request.url.toString(), 'https://llm.example.com/v1/messages');
      expect(request.headers['x-api-key'], 'test-key');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['model'], 'glm-4.7');
      expect(body['max_tokens'], 8);
      expect(body['stream'], false);
      final messages = (body['messages'] as List).cast<Map<String, dynamic>>();
      expect(messages, hasLength(1));
      expect(messages[0]['role'], 'user');
    });

    test('OpenAI 兼容：POST /v1/chat/completions 最小请求 + Bearer', () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        return jsonResponse({
          'choices': [
            {
              'message': {'role': 'assistant', 'content': 'pong'},
            },
          ],
        });
      });
      final catalog = makeCatalog(client);
      await catalog.testConnection(
        baseUrl: 'https://llm.example.com/v1/',
        apiKey: 'test-key',
        protocol: LlmProtocol.openaiCompatible,
        modelId: 'glm-4.7',
      );

      final request = requests.single;
      expect(request.url.toString(), 'https://llm.example.com/v1/chat/completions');
      expect(request.headers['authorization'], 'Bearer test-key');
      expect(request.headers.containsKey('x-api-key'), isFalse);
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['max_tokens'], 8);
      expect(body['stream'], false);
    });

    test('HTTP 404 → LlmConnectionException 带 statusCode（路径不对的常见错误）', () async {
      final client = MockClient((_) async => http.Response('Not Found', 404));
      final catalog = makeCatalog(client);
      await expectLater(
        catalog.testConnection(
          baseUrl: 'https://llm.example.com',
          apiKey: 'k',
          protocol: LlmProtocol.openaiCompatible,
          modelId: 'glm-4.7',
        ),
        throwsA(isA<LlmConnectionException>().having((e) => e.statusCode, 'statusCode', 404)),
      );
    });

    test('HTTP 401 → 异常 message 提示鉴权信息来自响应体', () async {
      final client = MockClient(
        (_) async => jsonResponse({
          'error': {'message': 'Incorrect API key'},
        }, status: 401),
      );
      final catalog = makeCatalog(client);
      await expectLater(
        catalog.testConnection(
          baseUrl: 'https://llm.example.com',
          apiKey: 'bad',
          protocol: LlmProtocol.openaiCompatible,
          modelId: 'glm-4.7',
        ),
        throwsA(
          isA<LlmConnectionException>()
              .having((e) => e.statusCode, 'statusCode', 401)
              .having((e) => e.message, 'message', contains('Incorrect API key')),
        ),
      );
    });
  });
}

/// 把 http.Client 适配成 dio 的 HttpClientAdapter（与 claude_summary_generator
/// 测试同款包装，记录原始请求供断言）。
final class _DioHttpClient implements dio.HttpClientAdapter {
  _DioHttpClient(this._inner);

  final http.Client _inner;

  @override
  void close({bool force = false}) => _inner.close();

  @override
  Future<dio.ResponseBody> fetch(
    dio.RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final request = http.Request(options.method, options.uri);
    options.headers.forEach(
      (String name, dynamic value) => request.headers[name] = value.toString(),
    );
    if (requestStream != null) {
      final bytes = await requestStream.fold<BytesBuilder>(
        BytesBuilder(),
        (builder, chunk) => builder..add(chunk),
      );
      request.bodyBytes = bytes.takeBytes();
    }
    final response = await _inner.send(request);
    final body = await response.stream.fold<BytesBuilder>(
      BytesBuilder(),
      (builder, chunk) => builder..add(chunk),
    );
    return dio.ResponseBody.fromBytes(
      body.takeBytes(),
      response.statusCode,
      headers: {
        for (final entry in response.headers.entries) entry.key: [entry.value],
      },
    );
  }
}
