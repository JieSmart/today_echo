/// 模型下载的网络层：可注入接口 + dio 实现，便于单元测试用假下载器替换。
library;

import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';

/// 可注入的下载器：把 [url] 下载到 [savePath]（父目录须已存在），
/// 期间以「累计已接收字节数」发进度事件；出错时以错误结束流。
abstract interface class ModelDownloader {
  Stream<int> download({required String url, required String savePath});
}

/// 基于 dio 的实现（自动跟随重定向，支持 GitHub release 的 302）。
final class DioModelDownloader implements ModelDownloader {
  DioModelDownloader({Dio? dio}) : _dio = dio ?? Dio();

  final Dio _dio;

  @override
  Stream<int> download({required String url, required String savePath}) {
    final controller = StreamController<int>();
    unawaited(
      Future<void>(() async {
        try {
          await _dio.download(
            url,
            savePath,
            onReceiveProgress: (received, total) {
              if (!controller.isClosed) {
                controller.add(received);
              }
            },
          );
          await controller.close();
        } catch (error, stackTrace) {
          controller.addError(error, stackTrace);
          await controller.close();
        }
      }),
    );
    return controller.stream;
  }
}

/// 测试辅助：同步构造一个假文件，模拟下载行为。
Future<void> writeFakeDownload(String savePath, List<int> bytes) async {
  final file = File(savePath);
  await file.parent.create(recursive: true);
  await file.writeAsBytes(bytes, flush: true);
}
