/// 模型下载的网络层：可注入接口 + dio 实现（断点续传、取消、测速），便于单元测试替换。
library;

import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';

/// 可注入的下载器。
abstract interface class ModelDownloader {
  /// 把 [url] 下载到 [savePath]（父目录须已存在）。
  ///
  /// [savePath] 已有部分内容时从其末尾续传（HTTP Range）；服务端不支持续传时从头下载。
  /// 期间以「该文件累计已接收字节数」发进度事件；出错或被 [cancel] 时以错误结束流。
  Stream<int> download({required String url, required String savePath});

  /// 测速：下载 [url] 的前 [sampleBytes] 字节，返回字节/秒与首字节耗时；失败时抛出。
  Future<({double bytesPerSecond, Duration latency})> probe(
    String url, {
    int sampleBytes,
    Duration timeout,
  });

  /// 取消正在进行的下载（已写入的部分保留）。
  void cancel();
}

/// 下载被 [ModelDownloader.cancel] 取消。
final class DownloadCancelled implements Exception {
  const DownloadCancelled();
}

/// 基于 dio 的实现（自动跟随重定向，支持 GitHub release 的 302 与 hf-mirror 的 LFS 跳转）。
final class DioModelDownloader implements ModelDownloader {
  DioModelDownloader({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 60),
            ),
          );

  final Dio _dio;
  CancelToken? _token;

  @override
  Stream<int> download({required String url, required String savePath}) {
    final controller = StreamController<int>();
    final token = _token = CancelToken();
    unawaited(() async {
      final file = File(savePath);
      final existing = file.existsSync() ? file.lengthSync() : 0;
      IOSink? sink;
      try {
        final response = await _dio.get<ResponseBody>(
          url,
          cancelToken: token,
          options: Options(
            responseType: ResponseType.stream,
            headers: {if (existing > 0) HttpHeaders.rangeHeader: 'bytes=$existing-'},
            validateStatus: (s) => s == 200 || s == 206 || s == 416,
          ),
        );
        if (response.statusCode == 416) {
          // 服务端认为 Range 越界：本地文件已完整。
          controller.add(existing);
          return;
        }
        final resume = response.statusCode == 206 && existing > 0;
        var received = resume ? existing : 0;
        sink = file.openWrite(mode: resume ? FileMode.append : FileMode.write);
        controller.add(received);
        await for (final chunk in response.data!.stream) {
          sink.add(chunk);
          received += chunk.length;
          controller.add(received);
        }
        await sink.flush();
      } on DioException catch (e, st) {
        if (CancelToken.isCancel(e)) {
          controller.addError(const DownloadCancelled(), st);
        } else {
          controller.addError(e, st);
        }
      } catch (e, st) {
        controller.addError(e, st);
      } finally {
        await sink?.close();
        if (identical(_token, token)) _token = null;
        await controller.close();
      }
    }());
    return controller.stream;
  }

  @override
  Future<({double bytesPerSecond, Duration latency})> probe(
    String url, {
    int sampleBytes = 1024 * 1024,
    Duration timeout = const Duration(seconds: 6),
  }) async {
    final watch = Stopwatch()..start();
    final token = CancelToken();
    final timer = Timer(timeout, token.cancel);
    try {
      final response = await _dio.get<ResponseBody>(
        url,
        cancelToken: token,
        options: Options(
          responseType: ResponseType.stream,
          headers: {HttpHeaders.rangeHeader: 'bytes=0-${sampleBytes - 1}'},
        ),
      );
      final latency = watch.elapsed;
      var got = 0;
      await for (final chunk in response.data!.stream) {
        got += chunk.length;
        if (got >= sampleBytes) break;
      }
      final secs = (watch.elapsed - latency).inMicroseconds / 1e6;
      return (bytesPerSecond: secs <= 0 ? got.toDouble() : got / secs, latency: latency);
    } finally {
      timer.cancel();
      if (!token.isCancelled) token.cancel();
    }
  }

  @override
  void cancel() => _token?.cancel();
}
