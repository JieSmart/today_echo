/// 数据根指针文件 `data-root.json`：记录用户自定义的数据存储位置。
///
/// 指针文件固定放在 application support 目录（数据根之外、应用容器之内），
/// 内容形如 `{"path": "...", "bookmark": "<base64 可空>"}`。macOS 沙盒下
/// 用户经 powerbox 选中的目录只有持 bookmark 才有持久读写权，见
/// echo_platform 的 `saveSecurityBookmark` / `resolveSecurityBookmark`。
///
/// 读取一律容错：文件缺失、JSON 损坏、path 为空、指向的目录已不存在，
/// 都返回 null（视为「使用默认位置」），绝不因指针问题阻断启动。
library;

import 'dart:convert';
import 'dart:io';

import 'package:echo_core/echo_core.dart' show EchoLog;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// 指针文件名（相对 application support 目录）。
const String dataRootPointerFileName = 'data-root.json';

/// 指针文件记录的一条数据根位置。
final class DataRootPointerEntry {
  const DataRootPointerEntry({required this.path, this.bookmark});

  /// 从指针文件的 JSON map 解析；字段缺失/类型不对返回 null。
  static DataRootPointerEntry? fromJson(Object? json) {
    if (json is! Map) {
      return null;
    }
    final path = json['path'];
    if (path is! String || path.isEmpty) {
      return null;
    }
    final bookmark = json['bookmark'];
    return DataRootPointerEntry(
      path: path,
      bookmark: bookmark is String && bookmark.isNotEmpty ? bookmark : null,
    );
  }

  /// 自定义数据根的绝对路径。
  final String path;

  /// macOS 沙盒安全作用域 bookmark（base64）；非沙盒或无 bookmark 为 null。
  final String? bookmark;

  Map<String, Object?> toJson() => {'path': path, 'bookmark': bookmark};
}

/// `data-root.json` 的读写。
final class DataRootPointer {
  /// 用指定指针文件构造（测试注入临时文件用）。
  DataRootPointer(this.file);

  /// 生产位置：application support 目录下的 `data-root.json`。
  /// 注意在数据根之外——自定义根被换掉甚至删掉时，指针本身不受影响。
  static Future<DataRootPointer> locate() async {
    final support = await getApplicationSupportDirectory();
    return DataRootPointer(File(p.join(support.path, dataRootPointerFileName)));
  }

  /// 指针文件位置。
  final File file;

  /// 读取有效的自定义数据根；任何异常都归为 null（无自定义）。
  ///
  /// 容错范围：文件缺失、读取/解析抛错、JSON 结构不对、path 缺失或为空、
  /// path 指向的目录已不存在（用户把目录挪走/删掉）。
  Future<DataRootPointerEntry?> read() async {
    String? text;
    try {
      text = await file.readAsString();
    } on FileSystemException {
      // 文件不存在（常规）或读不了：视为无自定义。
      EchoLog.debug('配置', '数据根指针不存在或不可读，使用默认位置');
      return null;
    }
    try {
      final entry = DataRootPointerEntry.fromJson(jsonDecode(text));
      if (entry == null) {
        EchoLog.warning('配置', '数据根指针结构无效，使用默认位置');
        return null;
      }
      if (!Directory(entry.path).existsSync()) {
        EchoLog.warning('配置', '数据根指针指向的目录已不存在，使用默认位置');
        return null;
      }
      EchoLog.debug('配置', '已采用自定义数据根（目录 ${p.basename(entry.path)}）');
      return entry;
    } on FormatException {
      // JSON 损坏：视为无自定义，绝不让坏文件挡住启动。
      EchoLog.warning('配置', '数据根指针 JSON 损坏，使用默认位置');
      return null;
    }
  }

  /// 写入指针（成功迁移 / 仅切换后调用）。目录不存在时先创建。
  ///
  /// 原子写：先写同目录 `.tmp` 再 rename 替换（POSIX rename 同目录原子
  /// 覆盖）。直接 writeAsString 断电 / 崩溃会留下截断的正文件——指针文件
  /// 在 application support 目录，用户不该需要手修它。
  Future<void> write(DataRootPointerEntry entry) async {
    try {
      await file.parent.create(recursive: true);
      const encoder = JsonEncoder.withIndent('  ');
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(encoder.convert(entry.toJson()));
      await tmp.rename(file.path);
      EchoLog.info('配置', '数据根指针已更新（目录 ${p.basename(entry.path)}）');
    } catch (error, stackTrace) {
      EchoLog.error('配置', '数据根指针写入失败（${error.runtimeType}）', null, stackTrace);
      rethrow;
    }
  }
}
