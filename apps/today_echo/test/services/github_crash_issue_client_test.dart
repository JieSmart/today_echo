/// GitHub 崩溃上报客户端：真实本地 HttpServer 驱动 HTTP 状态、请求体与超时，
/// 不联网、不只断言 URL。
library;

import 'dart:convert';
import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/services/crash_report/github_crash_issue_client.dart';

typedef _Handler = Future<void> Function(HttpRequest request);

final class _TestServer {
  _TestServer(this.server);

  final HttpServer server;
  final requests = <({String method, Uri uri, Map<String, String> headers, List<int> body})>[];

  Uri get base => Uri.parse('http://${server.address.host}:${server.port}');

  static Future<_TestServer> start(_Handler handler) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final result = _TestServer(server);
    server.listen((request) async {
      final body = await request.fold<List<int>>([], (all, chunk) => all..addAll(chunk));
      result.requests.add((
        method: request.method,
        uri: request.uri,
        headers: () {
          final headers = <String, String>{};
          request.headers.forEach((name, values) {
            headers[name.toLowerCase()] = values.join(',');
          });
          return headers;
        }(),
        body: body,
      ));
      await handler(request);
      await request.response.close();
    });
    return result;
  }
}

void main() {
  late _TestServer server;

  tearDown(() async {
    await server.server.close(force: true);
  });

  void json(HttpRequest request, int status, Map<String, Object?> body) {
    request.response.statusCode = status;
    request.response.headers.contentType = ContentType.json;
    request.response.write(jsonEncode(body));
  }

  Future<GitHubCrashIssueClient> clientWith(_Handler handler, {Duration? timeout}) async {
    server = await _TestServer.start(handler);
    return GitHubCrashIssueClient(
      apiBase: server.base,
      uploadBase: server.base,
      requestTimeout: timeout ?? const Duration(seconds: 5),
    );
  }

  test('createIssue 成功：POST JSON 带 token，返回 html_url', () async {
    final client = await clientWith((request) async {
      expect(request.method, 'POST');
      expect(request.uri.path, '/repos/${AppIdentity.githubRepository}/issues');
      request.response.statusCode = 201;
      request.response.headers.contentType = ContentType.json;
      request.response.write(
        jsonEncode({'html_url': 'https://github.com/${AppIdentity.githubRepository}/issues/42'}),
      );
    });

    final url = await client.createIssue(token: 'tok-1', title: '标题', body: '正文');

    expect(url.toString(), 'https://github.com/${AppIdentity.githubRepository}/issues/42');
    final sent = server.requests.single;
    expect(sent.headers['authorization'], 'Bearer tok-1');
    expect(sent.headers['accept'], contains('github+json'));
    final payload = jsonDecode(utf8.decode(sent.body)) as Map<String, dynamic>;
    expect(payload['title'], '标题');
    expect(payload['body'], '正文');
  });

  test('401 / 403 / 422 映射成可读异常并带状态码', () async {
    for (final (status, message) in [(401, '无效'), (403, '权限'), (422, '拒绝')]) {
      final client = await clientWith((request) async {
        json(request, status, {'message': 'nope'});
      });

      await expectLater(
        client.createIssue(token: 'bad', title: 't', body: 'b'),
        throwsA(
          isA<CrashIssueException>()
              .having((e) => e.statusCode, 'statusCode', status)
              .having((e) => e.message, 'message', contains(message)),
        ),
      );
      await server.server.close(force: true);
    }
  });

  test('201 但缺 html_url：明确失败，不返回假链接', () async {
    final client = await clientWith((request) async {
      json(request, 201, {'id': 7});
    });

    await expectLater(
      client.createIssue(token: 't', title: 't', body: 'b'),
      throwsA(isA<CrashIssueException>().having((e) => e.message, 'message', contains('issue 链接'))),
    );
  });

  test('响应超时：映射成「连接 GitHub 超时」', () async {
    final client = await clientWith((request) async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      json(request, 201, {'html_url': 'https://github.com/x/y/issues/1'});
    }, timeout: const Duration(milliseconds: 60));

    await expectLater(
      client.createIssue(token: 't', title: 't', body: 'b'),
      throwsA(isA<CrashIssueException>().having((e) => e.message, 'message', contains('超时'))),
    );
  });

  test('uploadArchive：先查 crash-reports release，再原样上传 zip 字节', () async {
    final archive = File(
      '${Directory.systemTemp.path}/echo_crash_${DateTime.now().microsecondsSinceEpoch}.zip',
    );
    final bytes = List<int>.generate(64, (i) => i);
    await archive.writeAsBytes(bytes);
    addTearDown(() async {
      if (await archive.exists()) await archive.delete();
    });

    final client = await clientWith((request) async {
      if (request.method == 'GET' &&
          request.uri.path ==
              '/repos/${AppIdentity.githubRepository}/releases/tags/crash-reports') {
        json(request, 200, {'id': 77});
        return;
      }
      if (request.method == 'POST' &&
          request.uri.path == '/repos/${AppIdentity.githubRepository}/releases/77/assets') {
        expect(request.uri.queryParameters['name'], 'echo-crash.zip');
        expect(request.headers.contentType?.mimeType, 'application/zip');
        expect(request.headers.contentLength, bytes.length);
        json(request, 201, {
          'browser_download_url':
              'https://github.com/x/y/releases/download/crash-reports/echo-crash.zip',
        });
        return;
      }
      fail('未预期的请求 ${request.method} ${request.uri}');
    });

    final url = await client.uploadArchive(
      token: 'tok-2',
      archive: archive,
      name: 'echo-crash.zip',
    );

    expect(url.toString(), contains('echo-crash.zip'));
    final upload = server.requests.last;
    expect(upload.method, 'POST');
    expect(upload.headers['authorization'], 'Bearer tok-2');
    expect(upload.body, bytes, reason: '上传的必须是压缩包原始字节');
    // 查 release 与上传是两次请求，顺序不能反。
    expect(server.requests, hasLength(2));
  });

  test('release 不存在时先创建 crash-reports release 再上传', () async {
    final archive = File(
      '${Directory.systemTemp.path}/echo_crash_create_${DateTime.now().microsecondsSinceEpoch}.zip',
    );
    await archive.writeAsBytes(const [1, 2, 3]);
    addTearDown(() async {
      if (await archive.exists()) await archive.delete();
    });

    final client = await clientWith((request) async {
      final path = request.uri.path;
      if (request.method == 'GET' && path.endsWith('/releases/tags/crash-reports')) {
        json(request, 404, {'message': 'Not Found'});
        return;
      }
      if (request.method == 'POST' && path.endsWith('/releases')) {
        final body = jsonDecode(utf8.decode(server.requests.last.body)) as Map<String, dynamic>;
        expect(body['tag_name'], 'crash-reports');
        json(request, 201, {'id': 88});
        return;
      }
      if (request.method == 'POST' && path.endsWith('/releases/88/assets')) {
        json(request, 201, {'browser_download_url': 'https://example.com/a.zip'});
        return;
      }
      fail('未预期的请求 ${request.method} $path');
    });

    await client.uploadArchive(token: 't', archive: archive, name: 'a.zip');
    expect(server.requests.map((r) => r.method), ['GET', 'POST', 'POST']);
  });
}
