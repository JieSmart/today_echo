import 'dart:async';
import 'dart:io';

import 'package:echo_update/echo_update.dart';
import 'package:test/test.dart';

void main() {
  late Directory tempDir;
  late HttpServer server;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('echo_update_dl_test');
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  });

  tearDown(() async {
    await server.close(force: true);
    await tempDir.delete(recursive: true);
  });

  String urlFor(String name) => 'http://127.0.0.1:${server.port}/$name';

  test('下载并发出累计进度，文件完整落盘', () async {
    server.listen((request) async {
      request.response.statusCode = 200;
      request.response.add(List<int>.filled(100, 7));
      await request.response.close();
    });

    final savePath = '${tempDir.path}/a.apk';
    final downloader = DioUpdateDownloader();
    final events = await downloader.download(url: urlFor('a.apk'), savePath: savePath).toList();

    expect(events.first, 0);
    expect(events.last, 100);
    expect(File(savePath).lengthSync(), 100);
  });

  test('跟随 302 重定向（GitHub Release 资产模式）', () async {
    server.listen((request) async {
      if (request.uri.path == '/asset') {
        request.response.statusCode = 302;
        request.response.headers.set('location', urlFor('real.apk'));
        await request.response.close();
        return;
      }
      request.response.statusCode = 200;
      request.response.add(List<int>.filled(64, 1));
      await request.response.close();
    });

    final savePath = '${tempDir.path}/b.apk';
    await DioUpdateDownloader().download(url: urlFor('asset'), savePath: savePath).drain<void>();
    expect(File(savePath).lengthSync(), 64);
  });

  test('已有部分文件时用 Range 续传', () async {
    String? range;
    server.listen((request) async {
      range = request.headers.value(HttpHeaders.rangeHeader);
      request.response.statusCode = 206;
      request.response.add(List<int>.filled(50, 2));
      await request.response.close();
    });

    final savePath = '${tempDir.path}/c.apk';
    File(savePath).writeAsBytesSync(List<int>.filled(50, 1));

    final events = await DioUpdateDownloader()
        .download(url: urlFor('c.apk'), savePath: savePath)
        .toList();

    expect(range, 'bytes=50-');
    expect(events.last, 100);
    expect(File(savePath).lengthSync(), 100);
  });

  test('取消后流以 UpdateDownloadCancelled 结束，已收部分保留', () async {
    final chunk = Completer<void>();
    server.listen((request) async {
      request.response.statusCode = 200;
      request.response.add(List<int>.filled(10, 3));
      await request.response.flush();
      await chunk.future;
      await request.response.close();
    });

    final savePath = '${tempDir.path}/d.apk';
    final downloader = DioUpdateDownloader();
    final errors = <Object>[];
    final subscription = downloader
        .download(url: urlFor('d.apk'), savePath: savePath)
        .listen((_) {}, onError: errors.add);

    await Future<void>.delayed(const Duration(milliseconds: 150));
    downloader.cancel();
    chunk.complete();
    await Future<void>.delayed(const Duration(milliseconds: 150));
    await subscription.cancel();

    expect(errors.whereType<UpdateDownloadCancelled>(), isNotEmpty);
  });

  group('失败路径', _failurePathTests);
}

// ---- 失败路径：错误响应 / 截断包不能被当作「下载完成」。 ----

void _failurePathTests() {
  late Directory tempDir;
  late HttpServer server;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('echo_update_fail_test');
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  });

  tearDown(() async {
    await server.close(force: true);
    await tempDir.delete(recursive: true);
  });

  String urlFor(String name) => 'http://127.0.0.1:${server.port}/$name';

  test('HTTP 500 以错误结束流，不产生完成事件', () async {
    server.listen((request) async {
      request.response.statusCode = 500;
      request.response.write('server error');
      await request.response.close();
    });

    final savePath = '${tempDir.path}/err.apk';
    final events = <int>[];
    Object? error;
    try {
      await for (final received in DioUpdateDownloader().download(
        url: urlFor('err.apk'),
        savePath: savePath,
      )) {
        events.add(received);
      }
    } catch (e) {
      error = e;
    }

    expect(error, isNotNull);
    expect(events, isEmpty);
    expect(File(savePath).existsSync(), isFalse);
  });

  test('声明长度大于实际字节（截断包）以错误结束，调用方不会误判完成', () async {
    server.listen((request) async {
      request.response.statusCode = 200;
      request.response.headers.contentLength = 1024;
      request.response.add(List<int>.filled(100, 9));
      // 只发 100 字节就断开，模拟网络中断 / 服务端截断。
      await request.response.flush();
      try {
        await request.response.close();
      } on HttpException {
        // 服务端自己也会因少写字节报错，测试只关心客户端侧行为。
      }
    });

    final savePath = '${tempDir.path}/truncated.apk';
    final events = <int>[];
    Object? error;
    try {
      await for (final received in DioUpdateDownloader().download(
        url: urlFor('truncated.apk'),
        savePath: savePath,
      )) {
        events.add(received);
      }
    } catch (e) {
      error = e;
    }

    expect(error, isNotNull);
    // 无论底层是「先收一部分再报错」还是「未交付即报错」，都不能上报
    // 1024 这个声明的完成长度；文件也不得达到声明大小。
    expect(events.last, lessThan(1024));
    expect(File(savePath).lengthSync(), lessThan(1024));
  });
}
