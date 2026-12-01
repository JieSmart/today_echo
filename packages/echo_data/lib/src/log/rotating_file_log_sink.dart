/// `echoLog` 的文件 sink：数据根 `logs/app.log`，2MB 轮转保留 1 份旧文件。
///
/// 写入走同步追加（日志量是「一行一事」级，不是高频流），保证崩溃发生的
/// 瞬间最后几行已经在磁盘上——异步缓冲会让崩溃报告恰好丢掉现场。
/// 任何 IO 异常都吞掉：日志失败不能反过来打断业务。
library;

import 'dart:convert';
import 'dart:io';

/// 默认单文件上限：2MB。
const int defaultLogMaxBytes = 2 * 1024 * 1024;

final class RotatingFileLogSink {
  RotatingFileLogSink(this.file, {this.maxBytes = defaultLogMaxBytes});

  final File file;

  /// 超过该字节数就轮转；默认 2MB。
  final int maxBytes;

  /// 追加一行（调用方在 [EchoLogSink] 里拿到的完整行）。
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
///
/// 读整个文件即可：单文件上限 2MB，且在崩溃路径上代码越短越可靠。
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
