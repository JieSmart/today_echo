/// 文件写入的真实实现：把总结 markdown 写盘（TextFileWriter 的 dart:io 版）。
library;

import 'dart:io';

import 'package:echo_core/echo_core.dart';

/// [TextFileWriter] 的文件系统实现（负责创建父目录）。
final class IoTextFileWriter implements TextFileWriter {
  const IoTextFileWriter();

  @override
  Future<void> write(String path, String content) async {
    final watch = Stopwatch()..start();
    EchoLog.verbose(EchoTag.data, '写文本文件（${content.length} 字）');
    final file = File(path);
    try {
      await file.parent.create(recursive: true);
      await file.writeAsString(content);
      EchoLog.debug(EchoTag.data, '文本文件写入完成（${content.length} 字，${watch.elapsedMilliseconds}ms）');
    } catch (error, stackTrace) {
      final detail = error is FileSystemException
          ? (error.osError?.message ?? '文件系统错误')
          : error.runtimeType.toString();
      EchoLog.error(EchoTag.data, '写文本文件失败（$detail）', null, stackTrace);
      rethrow;
    }
  }
}
