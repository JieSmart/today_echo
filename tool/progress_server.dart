/// 本地实时进度看板服务（无第三方依赖）。
///
/// - 静态服务 `docs/specs/logging-overhaul/`（`/` → gantt.html）；
/// - 监听 `progress.json` 变化，通过 SSE `/events` 推送给浏览器；
/// - 只绑定 127.0.0.1，仅本机可访问。
///
/// 运行：`dart run tool/progress_server.dart [port]`
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

const _defaultPort = 8765;

Future<void> main(List<String> args) async {
  final port = int.tryParse(args.isNotEmpty ? args.first : '') ?? _defaultPort;
  final root = Directory(Platform.script.resolve('../docs/specs/logging-overhaul/').toFilePath());
  final progressFile = File('${root.path}/progress.json');

  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  stdout.writeln('进度看板: http://127.0.0.1:$port/');
  stdout.writeln('进度源: ${progressFile.path}');

  final clients = <HttpResponse>{};
  String lastPayload = '';
  DateTime lastModified = DateTime.fromMillisecondsSinceEpoch(0);
  var lastLength = -1;

  Future<String> readPayload() async {
    try {
      return await progressFile.readAsString();
    } catch (_) {
      return '{"error":"progress.json 读取失败"}';
    }
  }

  void broadcast(String payload) {
    final dead = <HttpResponse>[];
    for (final client in clients) {
      try {
        client.write('event: progress\n');
        for (final line in payload.split('\n')) {
          client.write('data: $line\n');
        }
        client.write('\n');
      } catch (_) {
        dead.add(client);
      }
    }
    for (final client in dead) {
      clients.remove(client);
      try {
        client.close();
      } catch (_) {}
    }
  }

  Timer.periodic(const Duration(milliseconds: 500), (_) async {
    try {
      final stat = await progressFile.stat();
      if (stat.modified == lastModified && stat.size == lastLength) return;
      lastModified = stat.modified;
      lastLength = stat.size;
      final payload = await readPayload();
      if (payload == lastPayload) return;
      lastPayload = payload;
      broadcast(payload);
    } catch (_) {
      // 文件暂不可读：保持上一个快照，下一轮再试。
    }
  });

  Timer.periodic(const Duration(seconds: 15), (_) {
    for (final client in clients) {
      try {
        client.write(': ping\n\n');
      } catch (_) {}
    }
  });

  await for (final request in server) {
    unawaited(_handle(request, root, clients, readPayload));
  }
}

Future<void> _handle(
  HttpRequest request,
  Directory root,
  Set<HttpResponse> clients,
  Future<String> Function() readPayload,
) async {
  final response = request.response;
  try {
    final path = request.uri.path;
    if (path == '/events') {
      response
        ..statusCode = HttpStatus.ok
        ..headers.contentType = ContentType('text', 'event-stream', charset: 'utf-8')
        ..headers.set(HttpHeaders.cacheControlHeader, 'no-cache')
        ..headers.set(HttpHeaders.connectionHeader, 'keep-alive')
        ..bufferOutput = false;
      response.write('retry: 1000\n\n');
      final payload = await readPayload();
      response.write('event: progress\n');
      for (final line in payload.split('\n')) {
        response.write('data: $line\n');
      }
      response.write('\n');
      await response.flush();
      clients.add(response);
      return;
    }

    final relative = path == '/' || path.isEmpty ? 'gantt.html' : path.substring(1);
    if (relative.contains('..')) {
      response.statusCode = HttpStatus.forbidden;
      await response.close();
      return;
    }
    final file = File('${root.path}/$relative');
    if (!await file.exists()) {
      response.statusCode = HttpStatus.notFound;
      response.headers.contentType = ContentType.text;
      response.write('not found: $relative');
      await response.close();
      return;
    }
    response.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
    response.headers.contentType = _contentType(relative);
    await response.addStream(file.openRead());
    await response.close();
  } catch (error) {
    try {
      response.statusCode = HttpStatus.internalServerError;
      response.write('$error');
      await response.close();
    } catch (_) {}
  }
}

ContentType _contentType(String path) {
  if (path.endsWith('.html')) return ContentType('text', 'html', charset: 'utf-8');
  if (path.endsWith('.json')) return ContentType('application', 'json', charset: 'utf-8');
  if (path.endsWith('.md')) return ContentType('text', 'markdown', charset: 'utf-8');
  if (path.endsWith('.css')) return ContentType('text', 'css', charset: 'utf-8');
  if (path.endsWith('.js')) return ContentType('application', 'javascript', charset: 'utf-8');
  return ContentType.binary;
}
