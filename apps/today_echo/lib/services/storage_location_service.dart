/// 数据存储位置服务：校验目标路径、整根迁移数据、写数据根指针。
///
/// 职责（设置页「数据存储路径」行的后端）：
/// - 校验：目标可写（落临时文件）且目标卷剩余空间 ≥ 现数据根占用（模型
///   目录可能上 GB，用 `du` 语义递归求和）；
/// - 迁移：停录音 → 关数据库 → 后台 isolate 递归复制整根（带进度回调，
///   主 isolate 不卡）→ 校验（整树总字节数与 db 文件大小一致）→ 写指针
///   （含 macOS 沙盒 bookmark）；
/// - 仅切换：只写指针不迁移（用户接受空数据根起跑）。
///
/// 安全底线：指针只在复制与校验全部成功后写；失败绝不删旧数据。数据库
/// 关闭后仓储调用会抛错，由 UI 侧把用户阻断在进度层，重启后恢复。
library;

import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';
import 'package:path/path.dart' as p;

/// 校验结果：目标路径可写且空间充足，或失败原因。
sealed class StorageTargetCheck {
  const StorageTargetCheck();
}

/// 校验通过；携带现数据根占用字节数（供确认对话框展示）。
final class StorageTargetOk extends StorageTargetCheck {
  const StorageTargetOk({required this.currentBytes});

  /// 现数据根占用（递归）。
  final int currentBytes;
}

/// 目标路径与当前数据根关系非法：与当前根相同、包含当前根、或在当前根
/// 内部（后者复制时会自嵌套直到写爆磁盘，必须挡在复制之前）。
final class StorageTargetInvalid extends StorageTargetCheck {
  const StorageTargetInvalid({required this.reason});

  /// 人类可读的拒绝原因（UI 显示固定文案，此字段供日志与测试）。
  final String reason;
}

/// 目标路径不可写（落临时文件失败）。
final class StorageTargetNotWritable extends StorageTargetCheck {
  const StorageTargetNotWritable({required this.error});

  final Object error;
}

/// 目标卷剩余空间不足。
final class StorageTargetInsufficientSpace extends StorageTargetCheck {
  const StorageTargetInsufficientSpace({required this.freeBytes, required this.neededBytes});

  final int freeBytes;
  final int neededBytes;
}

/// 迁移失败（复制 / 校验环节出错）。指针未写、旧数据未动。
final class StorageMigrationException implements Exception {
  const StorageMigrationException(this.reason, [this.cause]);

  final String reason;
  final Object? cause;

  @override
  String toString() => 'StorageMigrationException: $reason${cause == null ? '' : '（$cause）'}';
}

/// 数据存储位置服务。
final class StorageLocationService {
  /// [currentRoot] 现数据根；[stopListening] 迁移前停录音；[closeDatabase]
  /// 迁移前关 drift 库；[freeBytes] 目标卷剩余空间（桌面默认 df）；[createBookmark]
  /// macOS 沙盒 bookmark 创建（测试与非 macOS 为 null）。
  StorageLocationService({
    required this._currentRoot,
    required this.pointer,
    required this._stopListening,
    required this._closeDatabase,
    Future<int> Function(String path)? freeBytes,
    this._createBookmark,
  }) : _freeBytes = freeBytes ?? DfDiskSpace().freeBytes;

  final Directory _currentRoot;
  final DataRootPointer pointer;
  final Future<void> Function() _stopListening;
  final Future<void> Function() _closeDatabase;
  final Future<int> Function(String path) _freeBytes;
  final Future<String?> Function(String path)? _createBookmark;

  /// 当前数据根路径（设置行标题显示用）。
  String get currentRootPath => _currentRoot.path;

  /// 递归求现数据根占用字节数（isolate 内做，模型目录上 GB 也不卡主 isolate）。
  ///
  /// 先取局部变量再进 isolate：闭包捕获 this 会连函数字段一起送过去，
  /// 跨 isolate 发送会失败。
  Future<int> currentBytes() {
    final sourcePath = _currentRoot.path;
    return Isolate.run(() => _treeSizeSync(Directory(sourcePath)));
  }

  /// 目标路径与当前数据根的非法关系描述；合法返回 null。
  ///
  /// 三种非法关系：target 与 current 相同；target 包含 current（把数据根
  /// 搬进自己的父树）；target 在 current 内部（复制自嵌套直到写爆磁盘）。
  /// 先 normalize 再比较（`/a/b/.`、尾斜杠、相对段都归一）。
  String? _pathRelationProblem(String targetPath) {
    final current = p.normalize(_currentRoot.path);
    final target = p.normalize(targetPath);
    if (p.equals(current, target)) {
      return '目标路径与当前数据目录相同';
    }
    if (p.isWithin(target, current)) {
      return '目标路径包含当前数据目录';
    }
    if (p.isWithin(current, target)) {
      return '目标路径在当前数据目录内部';
    }
    return null;
  }

  /// 校验目标路径：路径关系合法、可写（落临时文件并删除）、目标卷剩余
  /// 空间 ≥ 现数据根占用。
  Future<StorageTargetCheck> validate(String targetPath) async {
    final problem = _pathRelationProblem(targetPath);
    if (problem != null) {
      return StorageTargetInvalid(reason: problem);
    }
    try {
      final probe = File(_probePath(targetPath));
      await probe.parent.create(recursive: true);
      await probe.writeAsString('echo-probe');
      await probe.delete();
    } catch (error) {
      return StorageTargetNotWritable(error: error);
    }
    final current = await currentBytes();
    int free;
    try {
      free = await _freeBytes(targetPath);
    } catch (error) {
      // 剩余空间查不到时按「不确定」放行：可写已验证，空间由系统兜底
      // （复制中途失败也不会破坏旧数据）。
      echoLog('数据', '查询目标卷剩余空间失败，跳过空间校验：$error');
      return StorageTargetOk(currentBytes: current);
    }
    if (free < current) {
      return StorageTargetInsufficientSpace(freeBytes: free, neededBytes: current);
    }
    return StorageTargetOk(currentBytes: current);
  }

  /// 完整迁移：停录音 → 关数据库 → 复制整根（进度回调：已复制/总字节）→
  /// 校验 → 写指针（含 bookmark）。
  ///
  /// 失败抛 [StorageMigrationException]（含目标路径非法与写指针失败）；
  /// 指针只在成功后写，旧数据绝不删。
  Future<void> migrate({
    required String targetPath,
    void Function(int copiedBytes, int totalBytes)? onProgress,
  }) async {
    // 硬校验路径关系（防御纵深，不依赖 UI 层）：子目录目标会让 _copyTree
    // 把 target 内容再复制进 target 内部无限递归。
    final problem = _pathRelationProblem(targetPath);
    if (problem != null) {
      throw StorageMigrationException('目标路径非法：$problem');
    }
    echoLog('数据', '开始迁移数据到 $targetPath');
    await _stopListening();
    await _closeDatabase();
    try {
      final total = await _copyTree(targetPath, onProgress);
      await _verify(targetPath, total);
      // 写指针也纳入 try：bookmark 通道异常 / 指针写失败 = 迁移未完成，
      // 统一包装为 StorageMigrationException（指针未写，语义不变）。
      await _writePointer(targetPath);
    } on StorageMigrationException {
      rethrow;
    } catch (error, stackTrace) {
      echoLogError('数据', '迁移失败，指针未写、旧数据未动', error, stackTrace);
      throw StorageMigrationException('复制、校验或写指针失败', error);
    }
    echoLog('数据', '迁移完成（重启应用后生效）');
  }

  /// 仅切换不迁移：只写指针（新根按空数据起跑）。
  ///
  /// 同样拒绝与当前根的非法路径关系：指向当前根内部会让启动解析出
  /// 「数据根套在旧数据根里」的结构。
  Future<void> switchOnly({required String targetPath}) async {
    final problem = _pathRelationProblem(targetPath);
    if (problem != null) {
      throw StorageMigrationException('目标路径非法：$problem');
    }
    echoLog('数据', '仅切换数据根到 $targetPath（不迁移，重启后生效）');
    await _writePointer(targetPath);
  }

  Future<void> _writePointer(String targetPath) async {
    final bookmark = Platform.isMacOS ? await _createBookmark?.call(targetPath) : null;
    await pointer.write(DataRootPointerEntry(path: targetPath, bookmark: bookmark));
  }

  /// 在后台 isolate 里递归复制整个数据根到 [targetPath]，返回总字节数。
  ///
  /// 进度经 SendPort 每 4 MB 汇报一次（单文件内也有进度，模型大文件不再
  /// 长时间停滞）。复制为同步 I/O 跑在 isolate 里，主 isolate 不参与。
  Future<int> _copyTree(
    String targetPath,
    void Function(int copiedBytes, int totalBytes)? onProgress,
  ) async {
    final sourcePath = _currentRoot.path;
    final total = await Isolate.run(() => _treeSizeSync(Directory(sourcePath)));
    final port = ReceivePort();
    final isolate = await Isolate.spawn(_copyIsolateEntry, <Object?>[
      sourcePath,
      targetPath,
      port.sendPort,
    ]);
    var copied = 0;
    final done = Completer<void>();
    late final StreamSubscription<Object?> subscription;
    subscription = port.listen((message) {
      if (message is int) {
        copied += message;
        onProgress?.call(copied, total);
      } else if (message == _copyDone) {
        subscription.cancel();
        port.close();
        done.complete();
      } else if (message is Map && message['error'] is String) {
        subscription.cancel();
        port.close();
        isolate.kill(priority: Isolate.immediate);
        done.completeError(StorageMigrationException('复制失败：${message['error']}'));
      }
    });
    await done.future;
    return total;
  }

  /// 校验：目标树总字节数与源一致、db 文件大小一致（抽查）。
  Future<void> _verify(String targetPath, int totalBytes) async {
    final copiedTotal = await Isolate.run(() => _treeSizeSync(Directory(targetPath)));
    if (copiedTotal != totalBytes) {
      throw StorageMigrationException('校验失败：体积不一致（$totalBytes → $copiedTotal）');
    }
    final sourceDb = File('${_currentRoot.path}/db/$databaseFileName');
    if (sourceDb.existsSync()) {
      final targetDb = File('$targetPath/db/$databaseFileName');
      if (!targetDb.existsSync() || targetDb.lengthSync() != sourceDb.lengthSync()) {
        throw StorageMigrationException('校验失败：db 文件大小不一致');
      }
    }
  }

  /// 校验用临时文件路径。
  String _probePath(String targetPath) => '$targetPath/.echo_write_probe';
}

/// isolate 间「复制完成」哨兵消息。
const String _copyDone = 'done';

/// 复制 isolate 入口：同步递归复制，进度经 [SendPort] 发回。
void _copyIsolateEntry(List<Object?> args) {
  final sourcePath = args[0] as String;
  final targetPath = args[1] as String;
  final sendPort = args[2] as SendPort;
  try {
    _copyDirSync(Directory(sourcePath), Directory(targetPath), sendPort);
    sendPort.send(_copyDone);
  } catch (error) {
    sendPort.send(<String, Object?>{'error': error.toString()});
  }
}

/// 同步递归复制目录；跳过符号链接；每个文件按 1 MB 块复制，每 4 MB 上报。
void _copyDirSync(Directory source, Directory target, SendPort sendPort) {
  target.createSync(recursive: true);
  for (final entity in source.listSync(followLinks: false)) {
    final destinationPath = '${target.path}/${p.basename(entity.path)}';
    if (entity is Link) {
      continue;
    }
    if (entity is Directory) {
      _copyDirSync(entity, Directory(destinationPath), sendPort);
    } else if (entity is File) {
      _copyFileSync(entity.path, destinationPath, sendPort);
    }
  }
}

/// 单文件同步复制：1 MB 块读写，每 4 MB（或文件尾）上报已复制字节。
void _copyFileSync(String sourcePath, String targetPath, SendPort sendPort) {
  final target = File(targetPath);
  target.parent.createSync(recursive: true);
  final input = File(sourcePath).openSync();
  try {
    final output = target.openSync(mode: FileMode.write);
    try {
      const chunkSize = 1 << 20;
      const reportEvery = 4 << 20;
      final buffer = Uint8List(chunkSize);
      var pending = 0;
      while (true) {
        final read = input.readIntoSync(buffer, 0, chunkSize);
        if (read <= 0) {
          break;
        }
        output.writeFromSync(buffer, 0, read);
        pending += read;
        if (pending >= reportEvery) {
          sendPort.send(pending);
          pending = 0;
        }
      }
      if (pending > 0) {
        sendPort.send(pending);
      }
    } finally {
      output.closeSync();
    }
  } finally {
    input.closeSync();
  }
}

/// 递归求目录占用字节（isolate 内跑；跳过符号链接）。
int _treeSizeSync(Directory directory) {
  var total = 0;
  if (!directory.existsSync()) {
    return total;
  }
  for (final entity in directory.listSync(recursive: true, followLinks: false)) {
    if (entity is File) {
      total += entity.lengthSync();
    }
  }
  return total;
}
