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
}
