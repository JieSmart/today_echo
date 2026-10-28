/// 数据存储位置服务：迁移前预检、迁移数据、写数据根指针。
///
/// 职责（设置页「数据存储路径」行的后端）：
/// - 预检（[preflight]）：路径关系、目标形态（真实目录）、目标可写、源数据
///   根可读、源数据库有效、目标卷剩余空间——七项全过才允许迁移；
/// - 迁移：预检 → 停录音 → 空间复核 → `VACUUM INTO` 快照数据库到新位置 →
///   后台 isolate 复制其余目录（raw / denoised / summaries / models，排除
///   db，带进度回调，主 isolate 不卡）→ 校验 → 写指针（含 macOS 沙盒
///   bookmark）；
/// - 仅切换：只写指针不迁移（用户接受空数据根起跑），路径关系与目标形态
///   同样预检。
///
/// **迁移期间不关数据库**：drift 的 `close()` 会等流查询的暂停监听器交付
/// done 事件，监听器被 UI 订阅暂停时（如列表页滚走）永不恢复，close 实测
/// 永不返回（2026-10-28 真机迁移卡死）。改用 SQLite 的 `VACUUM INTO` 对
/// 打开中的库做一致性快照（含 WAL 内容、单文件无 WAL），应用全程可用；
/// 录音在复制前停止，普通目录由此静止。切换后重启生效，重启前旧库照常
/// 服务。
///
/// 安全底线：指针只在快照、复制与校验全部成功后写；失败绝不删旧数据。
library;

import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';
import 'package:path/path.dart' as p;

/// 预检失败类别（UI 据此映射提示文案）。
enum PreflightFailureKind {
  /// 与当前数据根相同、包含它、或在它内部。
  pathRelation,

  /// 目标已存在但不是真实目录（普通文件或符号链接）。
  targetNotDirectory,

  /// 目标不可写（落探针文件失败）。
  notWritable,

  /// 源数据根缺失、不可读或数据库损坏。
  sourceInvalid,

  /// 目标卷剩余空间不足。
  insufficientSpace,
}

/// 一条预检结果：检查名（中文，日志与报告用）+ 通过与否 + 失败详情。
final class PreflightItem {
  const PreflightItem.pass(this.name) : failure = null, detail = null;

  const PreflightItem.fail(this.name, this.failure, this.detail);

  final String name;
  final PreflightFailureKind? failure;
  final String? detail;

  bool get passed => failure == null;

  @override
  String toString() =>
      passed ? '$name：通过' : '$name：未通过（${failure!.name}${detail == null ? '' : '，$detail'}）';
}

/// 预检报告：一次迁移前检查的全部条目。
final class PreflightReport {
  const PreflightReport(this.items);

  final List<PreflightItem> items;

  bool get allPassed => items.every((i) => i.passed);

  /// 第一条未通过项（UI 提示用）。
  PreflightItem? get firstFailure {
    for (final item in items) {
      if (!item.passed) {
        return item;
      }
    }
    return null;
  }

  @override
  String toString() => items.map((i) => i.toString()).join('；');
}

/// 迁移失败（预检 / 快照 / 复制 / 校验环节出错）。指针未写、旧数据未动。
final class StorageMigrationException implements Exception {
  const StorageMigrationException(this.reason, [this.cause]);

  final String reason;
  final Object? cause;

  @override
  String toString() => 'StorageMigrationException: $reason${cause == null ? '' : '（$cause）'}';
}

/// 数据存储位置服务。
final class StorageLocationService {
  /// [currentRoot] 现数据根；[stopListening] 迁移前停录音；[snapshotDatabase]
  /// 把打开中的数据库一致性快照到目标文件（生产为 `VACUUM INTO`）；[freeBytes]
  /// 目标卷剩余空间（桌面默认 df）；[createBookmark] macOS 沙盒 bookmark
  /// 创建（测试与非 macOS 为 null）。
  StorageLocationService({
    required this._currentRoot,
    required this.pointer,
    required this._stopListening,
    required this._snapshotDatabase,
    Future<int> Function(String path)? freeBytes,
    this._createBookmark,
  }) : _freeBytes = freeBytes ?? DfDiskSpace().freeBytes;

  /// 数据库快照超时：正常毫秒级（库仅数十 MB），超时按迁移失败处理。
  static const _snapshotTimeout = Duration(seconds: 30);

  /// 空间查询超时：df 在挂死的卷上可能永远不返回，超时按「查不到」放行。
  static const _freeBytesTimeout = Duration(seconds: 10);

  final Directory _currentRoot;
  final DataRootPointer pointer;
  final Future<void> Function() _stopListening;
  final Future<void> Function(String targetDbPath) _snapshotDatabase;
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

  /// 迁移前预检：一次跑完全部检查，全部通过才允许迁移。
  ///
  /// 检查项（任一失败即不迁移，报告完整给出）：
  /// 1. 路径关系——与当前根相同 / 包含它 / 在它内部（失败即短路返回，
  ///    后续检查对非法目标无意义且可能有副作用）；
  /// 2. 目标形态——已存在时必须是真实目录（普通文件、符号链接都拒绝；
  ///    不存在则放行，迁移时创建）；
  /// 3. 目标可写——落探针文件并删除；
  /// 4. 源数据根——存在且顶层可读；
  /// 5. 源数据可读——整树遍历求占用（顺带验证全部文件可 stat）；
  /// 6. 源数据库——db 文件存在且带 SQLite 文件头（损坏的库快照无意义）；
  /// 7. 目标空间——剩余空间 ≥ 现占用；查不到 / 超时按「不确定」通过
  ///    （可写已验证，复制中途失败也不破坏旧数据，交由系统兜底）。
  Future<PreflightReport> preflight(String targetPath) async {
    final items = <PreflightItem>[];

    // 1. 路径关系（失败短路：对自嵌套目标做其余检查可能有副作用）。
    final problem = _pathRelationProblem(targetPath);
    if (problem != null) {
      return PreflightReport([
        PreflightItem.fail('路径关系', PreflightFailureKind.pathRelation, problem),
      ]);
    }
    items.add(const PreflightItem.pass('路径关系'));

    // 2. 目标形态：存在则必须是真实目录。
    final targetType = FileSystemEntity.typeSync(targetPath, followLinks: false);
    if (targetType == FileSystemEntityType.link) {
      items.add(PreflightItem.fail('目标形态', PreflightFailureKind.targetNotDirectory, '目标路径是符号链接'));
    } else if (targetType == FileSystemEntityType.file) {
      items.add(PreflightItem.fail('目标形态', PreflightFailureKind.targetNotDirectory, '目标路径是普通文件'));
    } else {
      items.add(const PreflightItem.pass('目标形态'));
    }

    // 3. 目标可写。
    try {
      final probe = File(_probePath(targetPath));
      await probe.parent.create(recursive: true);
      await probe.writeAsString('echo-probe');
      await probe.delete();
      items.add(const PreflightItem.pass('目标可写'));
    } catch (error) {
      items.add(PreflightItem.fail('目标可写', PreflightFailureKind.notWritable, '$error'));
    }

    // 4. 源数据根存在。
    final sourceType = FileSystemEntity.typeSync(_currentRoot.path, followLinks: false);
    if (sourceType != FileSystemEntityType.directory) {
      items.add(PreflightItem.fail('源数据根存在', PreflightFailureKind.sourceInvalid, '源数据目录缺失或不是目录'));
      return PreflightReport(items);
    }
    items.add(const PreflightItem.pass('源数据根存在'));

    // 5. 源数据可读（整树求占用，顺带验证全部文件可 stat）。
    var current = 0;
    var sourceReadable = true;
    try {
      current = await currentBytes();
    } catch (error) {
      sourceReadable = false;
      items.add(PreflightItem.fail('源数据可读', PreflightFailureKind.sourceInvalid, '$error'));
    }
    if (sourceReadable) {
      items.add(const PreflightItem.pass('源数据可读'));

      // 6. 源数据库有效（存在 + SQLite 头）。
      final dbFile = File(p.join(_currentRoot.path, databaseDirName, databaseFileName));
      String? dbProblem;
      if (!dbFile.existsSync()) {
        dbProblem = '数据库文件缺失';
      } else {
        final header = _sqliteHeaderOf(dbFile);
        if (header == null) {
          dbProblem = '数据库文件不是合法 SQLite（头不符或读不了）';
        }
      }
      items.add(
        dbProblem == null
            ? const PreflightItem.pass('源数据库有效')
            : PreflightItem.fail('源数据库有效', PreflightFailureKind.sourceInvalid, dbProblem),
      );
    }

    // 7. 目标空间。
    int? free;
    try {
      free = await _freeBytes(targetPath).timeout(_freeBytesTimeout);
    } catch (error) {
      // 剩余空间查不到 / 查询超时（挂死的卷上 df 永不返回）时按「不确定」
      // 通过：可写已验证，空间由系统兜底（复制中途失败也不会破坏旧数据）。
      echoLog('数据', '查询目标卷剩余空间失败，跳过空间校验：$error');
      items.add(const PreflightItem.pass('目标空间'));
    }
    if (free != null) {
      items.add(
        free >= current
            ? PreflightItem.pass('目标空间')
            : PreflightItem.fail(
                '目标空间',
                PreflightFailureKind.insufficientSpace,
                '需要 $current 字节，仅剩 $free 字节',
              ),
      );
    }
    return PreflightReport(items);
  }

  /// 完整迁移：预检（全过才动磁盘）→ 停录音 → 空间复核 → `VACUUM INTO`
  /// 快照数据库 → 复制其余目录（进度回调：已复制/总字节）→ 校验 → 写指针
  /// （含 bookmark）。
  ///
  /// 不关数据库（原因见库头注释）：快照经生产连接的 `VACUUM INTO` 完成，
  /// 一致且含 WAL；复制排除 db 目录。失败抛 [StorageMigrationException]
  /// （含预检未通过、目标路径非法、快照与写指针失败）；指针只在成功后写，
  /// 旧数据绝不删。
  Future<void> migrate({
    required String targetPath,
    void Function(int copiedBytes, int totalBytes)? onProgress,
  }) async {
    // 预检全过才继续（路径关系非法也在这里拦截，防御纵深不依赖 UI 层）。
    final report = await preflight(targetPath);
    if (!report.allPassed) {
      throw StorageMigrationException('迁移前检查未通过：$report');
    }
    echoLog('数据', '迁移前检查全部通过（${report.items.length} 项），开始迁移数据到 $targetPath');
    await _stopListening();
    // 停录音后源数据静止；目标卷空间可能被其他进程吃掉（预检与迁移之间
    // 的时间窗），快照前复核一次。占用重算一次（源树此刻不变，重复 stat
    // 成本可忽略）。
    final needed = await currentBytes();
    int? free;
    try {
      free = await _freeBytes(targetPath).timeout(_freeBytesTimeout);
    } catch (_) {
      free = null;
    }
    if (free != null && free < needed) {
      throw StorageMigrationException(
        '迁移前检查未通过：目标卷剩余空间不足'
        '（需要 $needed 字节，仅剩 $free 字节）',
      );
    }
    try {
      // 先快照数据库（父目录先建好；超时按失败，库只有几十 MB 不会真超）。
      final targetDb = File(p.join(targetPath, 'db', databaseFileName));
      await targetDb.parent.create(recursive: true);
      await _snapshotDatabase(targetDb.path).timeout(_snapshotTimeout);
      final total = await _copyTree(targetPath, onProgress);
      await _verify(targetPath, total);
      // 写指针也纳入 try：bookmark 通道异常 / 指针写失败 = 迁移未完成，
      // 统一包装为 StorageMigrationException（指针未写，语义不变）。
      await _writePointer(targetPath);
    } on StorageMigrationException {
      rethrow;
    } catch (error, stackTrace) {
      echoLogError('数据', '迁移失败，指针未写、旧数据未动', error, stackTrace);
      throw StorageMigrationException('快照、复制、校验或写指针失败', error);
    }
    echoLog('数据', '迁移完成（重启应用后生效）');
  }

  /// 仅切换不迁移：只写指针（新根按空数据起跑）。
  ///
  /// 同样先过路径关系与目标形态两项预检：指向当前根内部会让启动解析出
  /// 「数据根套在旧数据根里」的结构；目标是文件 / 符号链接时启动解析会
  /// 静默回退默认位置（指针等于没写），必须提前拒绝。路径不存在则放行
  /// （启动时 ensure() 会创建）。
  Future<void> switchOnly({required String targetPath}) async {
    final problem = _pathRelationProblem(targetPath);
    if (problem != null) {
      throw StorageMigrationException('目标路径非法：$problem');
    }
    final targetType = FileSystemEntity.typeSync(targetPath, followLinks: false);
    if (targetType == FileSystemEntityType.link || targetType == FileSystemEntityType.file) {
      final described = targetType == FileSystemEntityType.link ? '符号链接' : '普通文件';
      throw StorageMigrationException('目标路径非法：目标不是目录（$described）');
    }
    echoLog('数据', '仅切换数据根到 $targetPath（不迁移，重启后生效）');
    await _writePointer(targetPath);
  }

  Future<void> _writePointer(String targetPath) async {
    final bookmark = Platform.isMacOS ? await _createBookmark?.call(targetPath) : null;
    await pointer.write(DataRootPointerEntry(path: targetPath, bookmark: bookmark));
  }

  /// 在后台 isolate 里递归复制数据根到 [targetPath]，返回总字节数。
  ///
  /// 根级 `db/` 目录不复制（数据库已由 `VACUUM INTO` 快照到目标，打开中的
  /// 库文件不能直接拷）。进度经 SendPort 每 4 MB 汇报一次（单文件内也有
  /// 进度，模型大文件不再长时间停滞）。复制为同步 I/O 跑在 isolate 里，
  /// 主 isolate 不参与。
  Future<int> _copyTree(
    String targetPath,
    void Function(int copiedBytes, int totalBytes)? onProgress,
  ) async {
    final sourcePath = _currentRoot.path;
    final total = await Isolate.run(
      () => _treeSizeSync(Directory(sourcePath), excludeRootChild: databaseDirName),
    );
    final port = ReceivePort();
    final isolate = await Isolate.spawn(_copyIsolateEntry, <Object?>[
      sourcePath,
      targetPath,
      port.sendPort,
      databaseDirName,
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

  /// 校验：目标树（排除 db）总字节数与源一致、快照出的 db 是合法 SQLite 文件。
  ///
  /// db 不比大小——`VACUUM INTO` 产物是整理过的单文件（无 WAL、碎片回收），
  /// 体积与源文件天然不同；只验 SQLite 文件头。体积口径两侧都排除根级 db：
  /// 源侧复制时排除，目标侧的 db 是快照产物、不属复制体积。
  Future<void> _verify(String targetPath, int totalBytes) async {
    final copiedTotal = await Isolate.run(
      () => _treeSizeSync(Directory(targetPath), excludeRootChild: databaseDirName),
    );
    if (copiedTotal != totalBytes) {
      throw StorageMigrationException('校验失败：体积不一致（$totalBytes → $copiedTotal）');
    }
    final targetDb = File('$targetPath/db/$databaseFileName');
    if (!targetDb.existsSync()) {
      throw StorageMigrationException('校验失败：目标 db 缺失');
    }
    if (_sqliteHeaderOf(targetDb) == null) {
      throw StorageMigrationException('校验失败：目标 db 不是合法 SQLite 文件');
    }
  }

  /// 读文件头并校验 SQLite 魔数；合法返回文件头（供进一步判断），否则 null。
  String? _sqliteHeaderOf(File file) {
    try {
      final header = file.openSync().readSync(_sqliteHeaderLength);
      if (header.length < _sqliteHeader.length) {
        return null;
      }
      final text = String.fromCharCodes(header.sublist(0, _sqliteHeader.length));
      return text == _sqliteHeader ? text : null;
    } catch (_) {
      return null;
    }
  }

  /// 校验用临时文件路径。
  String _probePath(String targetPath) => '$targetPath/.echo_write_probe';
}

/// isolate 间「复制完成」哨兵消息。
const String _copyDone = 'done';

/// SQLite 文件头的魔数（文件以 `SQLite format 3\0` 开头，15 字符 + NUL）。
const String _sqliteHeader = 'SQLite format 3';

const int _sqliteHeaderLength = 16;

/// 数据根下数据库目录名（迁移复制时排除，库由快照落到目标）。
const String databaseDirName = 'db';

/// 复制 isolate 入口：同步递归复制，进度经 [SendPort] 发回。
void _copyIsolateEntry(List<Object?> args) {
  final sourcePath = args[0] as String;
  final targetPath = args[1] as String;
  final sendPort = args[2] as SendPort;
  final excludeRootChild = args[3] as String?;
  try {
    _copyDirSync(
      Directory(sourcePath),
      Directory(targetPath),
      sendPort,
      excludeRootChild: excludeRootChild,
    );
    sendPort.send(_copyDone);
  } catch (error) {
    sendPort.send(<String, Object?>{'error': error.toString()});
  }
}

/// 同步递归复制目录；跳过符号链接；每个文件按 1 MB 块复制，每 4 MB 上报。
///
/// [excludeRootChild] 只在根层生效（跳过同名直接子项，用于排除 db 目录），
/// 子目录递归时不带这个排除。
void _copyDirSync(
  Directory source,
  Directory target,
  SendPort sendPort, {
  String? excludeRootChild,
  bool isRoot = true,
}) {
  target.createSync(recursive: true);
  for (final entity in source.listSync(followLinks: false)) {
    final name = p.basename(entity.path);
    if (isRoot && name == excludeRootChild) {
      continue;
    }
    final destinationPath = '${target.path}/$name';
    if (entity is Link) {
      continue;
    }
    if (entity is Directory) {
      _copyDirSync(entity, Directory(destinationPath), sendPort, isRoot: false);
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
///
/// [excludeRootChild] 只在根层跳过同名直接子项（复制与校验同口径，排除
/// db 目录），子目录递归不带此排除。
int _treeSizeSync(Directory directory, {String? excludeRootChild, bool isRoot = true}) {
  var total = 0;
  if (!directory.existsSync()) {
    return total;
  }
  for (final entity in directory.listSync(followLinks: false)) {
    if (isRoot && p.basename(entity.path) == excludeRootChild) {
      continue;
    }
    if (entity is Link) {
      continue;
    }
    if (entity is Directory) {
      total += _treeSizeSync(entity, isRoot: false);
    } else if (entity is File) {
      total += entity.lengthSync();
    }
  }
  return total;
}
