/// 验收测试的平台小件的真实实现：文件写入、文件删除、磁盘空间、系统通知替身。
///
/// - [IoTextFileWriter]：[TextFileWriter] 的 dart:io 实现（写总结 markdown）；
/// - [IoFileDeleter]：[FileDeleter] 的 dart:io 实现（保留策略清理真实删文件）；
/// - [AlwaysFreeDiskSpace]：[DiskSpace] 替身，恒返回充裕空间（验收不测磁盘告警）；
/// - [RecordingNotifier]：[Notifier] 替身，记录通知内容供断言。
library;

import 'dart:io';

import 'package:echo_core/echo_core.dart';

/// [TextFileWriter] 的文件系统实现：自动创建父目录后写入字符串。
final class IoTextFileWriter implements TextFileWriter {
  @override
  Future<void> write(String path, String content) async {
    final file = File(path);
    await file.parent.create(recursive: true);
    await file.writeAsString(content, flush: true);
  }
}

/// [FileDeleter] 的文件系统实现：删除文件；不存在视为已删除。
final class IoFileDeleter implements FileDeleter {
  @override
  Future<void> delete(String path) async {
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  }
}

/// [DiskSpace] 替身：恒返回 1 TB 剩余空间。
final class AlwaysFreeDiskSpace implements DiskSpace {
  @override
  Future<int> freeBytes(String path) async => 1 << 40;
}

/// [Notifier] 替身：记录每次通知，供测试断言。
final class RecordingNotifier implements Notifier {
  /// 捕获到的通知（title/body/payload）。
  final List<({String title, String body, String? payload})> notifications = [];

  @override
  Future<void> show({required String title, required String body, String? payload}) async {
    notifications.add((title: title, body: body, payload: payload));
  }
}
