/// 本地 markdown 文件写入的可注入小接口（便于测试，不直接依赖 dart:io）。
library;

abstract interface class TextFileWriter {
  /// 把 [content] 写入 [path]（必要时由实现负责创建父目录）。
  Future<void> write(String path, String content);
}
