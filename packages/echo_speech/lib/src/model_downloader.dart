/// 模型下载的网络层：可注入接口 + dio 实现（断点续传、取消、测速），便于单元测试替换。
library;

import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:echo_core/echo_core.dart' show EchoLog, echoLogOrigin;

/// 可注入的下载器。
abstract interface class ModelDownloader {
  /// 把 [url] 下载到 [savePath]（父目录须已存在）。
  ///
  /// [savePath] 已有部分内容时从其末尾续传（HTTP Range）；服务端不支持续传时从头下载。
  /// 期间以「该文件累计已接收字节数」发进度事件；出错或被 [cancel] 时以错误结束流。
  Stream<int> download({required String url, required String savePath});

  /// 连通性探测：对 [url] 发 1 字节 Range 请求，能拿到 HTTP 响应即算可达，
  /// 返回往返耗时；连不上或超时抛出。
  Future<Duration> probe(String url, {Duration timeout});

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
      final watch = Stopwatch()..start();
      EchoLog.debug(
        '语音',
        '模型下载开始：${echoLogOrigin(url)} → ${savePath.split('/').last}'
            '${existing > 0 ? '（续传 $existing 字节）' : ''}',
      );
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
          EchoLog.debug('语音', '模型下载：服务端判定已完整（$existing 字节）');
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
        EchoLog.debug(
          '语音',
          '模型下载完成：${savePath.split('/').last}，$received 字节'
              '${resume ? '（续传）' : ''}，耗时 ${watch.elapsedMilliseconds}ms',
        );
      } on DioException catch (e, st) {
        if (CancelToken.isCancel(e)) {
          EchoLog.warning('语音', '模型下载已取消（${savePath.split('/').last}）');
          controller.addError(const DownloadCancelled(), st);
        } else {
          EchoLog.error('语音', '模型下载失败（${savePath.split('/').last}，${e.type.name}）', e, st);
          controller.addError(e, st);
        }
      } catch (e, st) {
        EchoLog.error('语音', '模型下载失败（${savePath.split('/').last}）', e, st);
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
  Future<Duration> probe(String url, {Duration timeout = const Duration(seconds: 10)}) async {
    final watch = Stopwatch()..start();
    final token = CancelToken();
    final timer = Timer(timeout, token.cancel);
    try {
      // 只取 1 个字节：与 curl 探活同量级，响应头到达即认为网络可达，
      // 不再依赖短时间内拉满 1MB 的下载速度。
      await _dio.get<ResponseBody>(
        url,
        cancelToken: token,
        options: Options(
          responseType: ResponseType.stream,
          headers: {HttpHeaders.rangeHeader: 'bytes=0-0'},
        ),
      );
      EchoLog.debug('语音', '下载源探测成功：${echoLogOrigin(url)}（${watch.elapsedMilliseconds}ms）');
      return watch.elapsed;
    } catch (error) {
      EchoLog.warning('语音', '下载源探测失败：${echoLogOrigin(url)}（${error.runtimeType}）');
      rethrow;
    } finally {
      timer.cancel();
      if (!token.isCancelled) token.cancel();
    }
  }

  @override
  void cancel() {
    EchoLog.debug('语音', '模型下载取消请求');
    _token?.cancel();
  }
}
