/// `DiskSpace` 的桌面实现：通过 `df -k` 查询剩余空间。
///
/// 选择理由：pub.dev 上的 disk_space_plus / storage_space 均不支持 macOS 且
/// 一年多未更新；桌面端（macOS / Linux）`df` 命令稳定可用。Android 无法依赖
/// 外部命令，运行时会抛 [UnsupportedError]，app 层届时可注入基于平台通道的
/// 实现（或在接入 Android 时补充 statvfs FFI 实现）。
library;

import 'dart:io';

import 'package:echo_core/echo_core.dart';

/// 用 `df -k <path>` 查询所在卷的剩余可用空间。
class DfDiskSpace implements DiskSpace {
  /// 构造函数；[runProcess] 便于测试注入假输出。
  DfDiskSpace({
    Future<ProcessResult> Function(String executable, List<String> arguments)? runProcess,
  }) : _runProcess = runProcess ?? Process.run;

  final Future<ProcessResult> Function(String executable, List<String> arguments) _runProcess;

  @override
  Future<int> freeBytes(String path) async {
    if (Platform.isAndroid || Platform.isIOS) {
      EchoLog.warning('数据', 'DfDiskSpace 不支持移动平台，需由 app 层注入实现');
      throw UnsupportedError('DfDiskSpace 仅支持桌面平台；移动端请注入平台通道或 FFI 实现');
    }
    final watch = Stopwatch()..start();
    final result = await _runProcess('df', ['-k', path]);
    if (result.exitCode != 0) {
      EchoLog.error('数据', 'df -k 查询失败（exit ${result.exitCode}）');
      throw StateError('df -k $path 失败（exit ${result.exitCode}）');
    }
    try {
      final bytes = _parseDfOutput(result.stdout as String);
      EchoLog.debug(
        '数据',
        '磁盘剩余空间：${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB'
            '（${watch.elapsedMilliseconds}ms）',
      );
      return bytes;
    } catch (error) {
      EchoLog.error('数据', 'df 输出解析失败（$error）');
      rethrow;
    }
  }

  /// 解析 `df -k` 输出：取数据行（最后一行）第 4 列（Available，单位 KiB）。
  ///
  /// macOS 与 Linux 的表头列数不同，但数据行第 4 列语义一致。
  static int _parseDfOutput(String output) {
    final lines = output.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
    if (lines.length < 2) {
      throw StateError('df 输出格式异常：$output');
    }
    final fields = lines.last.split(RegExp(r'\s+'));
    if (fields.length < 4) {
      throw StateError('df 数据行列数不足：${lines.last}');
    }
    final kib = int.tryParse(fields[3]);
    if (kib == null) {
      throw StateError('df 数据行无法解析：${lines.last}');
    }
    // 以 1024 为底换算为字节；df 末行数字可能带溢出修饰，int.tryParse 足够。
    return kib * 1024;
  }
}
