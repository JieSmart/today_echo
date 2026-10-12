/// 文件写入的真实实现：把总结 markdown 写盘（TextFileWriter 的 dart:io 版）。
library;

import 'dart:io';

import 'package:echo_core/echo_core.dart';

/// [TextFileWriter] 的文件系统实现（负责创建父目录）。
final class IoTextFileWriter implements TextFileWriter {
  const IoTextFileWriter();

  @override
  Future<void> write(String path, String content) async {
    final file = File(path);
    await file.parent.create(recursive: true);
    await file.writeAsString(content);
  }
}
