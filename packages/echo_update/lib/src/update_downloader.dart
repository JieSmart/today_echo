/// 安装包下载：dio 流式写入文件，支持进度事件、取消与 HTTP Range 续传。
///
/// 与 `echo_speech` 的模型下载器同模式（自动跟随重定向，兼容 GitHub
/// Release 资产的 302 跳转），但作为独立实现留在更新层，避免把 sherpa
/// 依赖拖进来。
library;

import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';

/// 可注入的安装包下载器。
abstract interface class UpdateDownloader {
  /// 把 [url] 下载到 [savePath]（父目录须已存在）。
  ///
  /// [savePath] 已有部分内容时从其末尾续传（HTTP Range）；服务端不支持
  /// 续传时从头覆盖。期间以「该文件累计已接收字节数」发进度事件；出错或
  /// 被 [cancel] 时以错误结束流。
  Stream<int> download({required String url, required String savePath});

  /// 取消正在进行的下载（已写入的部分保留，下次调用 [download] 可续传）。
  void cancel();
}

/// 下载被 [UpdateDownloader.cancel] 取消。
final class UpdateDownloadCancelled implements Exception {
  const UpdateDownloadCancelled();

  @override
  String toString() => 'UpdateDownloadCancelled';
}

/// 基于 dio 的实现。
final class DioUpdateDownloader implements UpdateDownloader {
  DioUpdateDownloader({
    Dio? dio,
    this.connectTimeout = const Duration(seconds: 15),
    this.receiveTimeout = const Duration(seconds: 120),
  }) : _dio =
           dio ?? Dio(BaseOptions(connectTimeout: connectTimeout, receiveTimeout: receiveTimeout));

  final Dio _dio;
  final Duration connectTimeout;
  final Duration receiveTimeout;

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
            validateStatus: (status) => status == 200 || status == 206 || status == 416,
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
          controller.addError(const UpdateDownloadCancelled(), st);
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
  void cancel() => _token?.cancel();
}
