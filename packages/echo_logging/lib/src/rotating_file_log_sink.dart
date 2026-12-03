/// `EchoLog` 的文件 sink：同步追加 + 轮转，保留 1 份旧档。
///
/// 由 Dart 直接写数据根下的日志文件；不再经过任何原生落盘通道。单文件默认
/// 8MB，超过后当前文件改名为 `.1`（覆盖旧档），新文件从空开始。写失败
///（磁盘满 / 权限 / 文件被占用）静默放弃本行，绝不影响业务。
library;

import 'dart:convert';
import 'dart:io';

const int defaultLogMaxBytes = 8 * 1024 * 1024;

final class RotatingFileLogSink {
  RotatingFileLogSink(this.file, {this.maxBytes = defaultLogMaxBytes});

  final File file;
  final int maxBytes;

  /// 追加一行（调用方传入已格式化的完整日志文本）。
  void write(String line) {
    final payload = '$line\n';
    try {
      file.parent.createSync(recursive: true);
      _rotateIfNeeded(utf8.encode(payload).length);
      file.writeAsStringSync(payload, mode: FileMode.append, flush: true);
    } catch (_) {
      // 磁盘满 / 权限不足 / 文件被占用：静默放弃本行。
    }
  }

  void _rotateIfNeeded(int incomingBytes) {
    if (!file.existsSync()) return;
    if (file.lengthSync() + incomingBytes <= maxBytes) return;
    final old = File('${file.path}.1');
    if (old.existsSync()) old.deleteSync();
    file.renameSync(old.path);
  }
}

/// 从日志文件尾部读最近 [maxLines] 行（崩溃报告只带现场，不搬全量日志）。
final class LogTailReader {
  const LogTailReader._();

  static Future<List<String>> readTail(File file, {int maxLines = 200}) async {
    if (!await file.exists()) return const [];
    String text;
    try {
      text = await file.readAsString();
    } catch (_) {
      return const [];
    }
    final lines = text.split('\n');
    // 末尾换行会产出一个空串，去掉它再取尾部。
    if (lines.isNotEmpty && lines.last.isEmpty) lines.removeLast();
    if (lines.length <= maxLines) return lines;
    return lines.sublist(lines.length - maxLines);
  }
}
