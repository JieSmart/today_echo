/// 应用本地状态：数据目录下的 JSON 小文件，跨重启记录「上次是否在监听」。
///
/// Android 14+ 不允许开机自启麦克风前台服务，改为：下次打开 App 时据此
/// 自动恢复监听（macOS 由登录自启 + 常驻进程覆盖，此文件同样无害）。
library;

import 'dart:convert';
import 'dart:io';

/// 本地状态存储（文件读写可注入以便测试）。
final class AppLocalState {
  AppLocalState(this.filePath, {IOFactory ioFactory = const _DefaultIoFactory()}) : _io = ioFactory;

  /// 状态文件的绝对路径。
  final String filePath;

  final IOFactory _io;

  static const listeningKey = 'listening';

  /// 读取「是否在监听」标记；文件不存在或损坏时返回 false。
  Future<bool> readListeningFlag() async {
    try {
      final text = await _io.readAsString(filePath);
      final json = jsonDecode(text);
      return json is Map && json[listeningKey] == true;
    } catch (_) {
      return false;
    }
  }

  /// 写入「是否在监听」标记；写入失败静默忽略（只影响恢复体验）。
  Future<void> writeListeningFlag(bool value) async {
    try {
      await _io.writeAsString(filePath, jsonEncode({listeningKey: value}));
    } catch (_) {
      // 状态文件写失败不影响主流程。
    }
  }
}

/// 文件读写抽象（测试注入内存实现）。
abstract interface class IOFactory {
  Future<String> readAsString(String path);

  Future<void> writeAsString(String path, String content);
}

final class _DefaultIoFactory implements IOFactory {
  const _DefaultIoFactory();

  @override
  Future<String> readAsString(String path) => File(path).readAsString();

  @override
  Future<void> writeAsString(String path, String content) async {
    final file = File(path);
    await file.parent.create(recursive: true);
    await file.writeAsString(content);
  }
}

/// 内存版 [IOFactory]（测试用）。
final class InMemoryIoFactory implements IOFactory {
  final Map<String, String> files = {};

  @override
  Future<String> readAsString(String path) async {
    final content = files[path];
    if (content == null) {
      throw FileSystemException('不存在', path);
    }
    return content;
  }

  @override
  Future<void> writeAsString(String path, String content) async {
    files[path] = content;
  }
}
