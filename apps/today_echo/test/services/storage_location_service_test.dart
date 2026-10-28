/// StorageLocationService（数据存储位置服务）测试。
///
/// 用临时目录构造假数据根，验证：预检七项（路径关系 / 目标形态 / 可写 /
/// 源数据根 / 源可读 / 源数据库 / 空间）、快照调用、复制完整性（排除 db）、
/// 进度回调、失败时不写指针。数据库快照用写假 SQLite 文件的假回调，不涉及
/// 真实 drift（真库实证见 echo_data 的 vacuum_into_test）。
library;

import 'dart:io';

import 'package:echo_data/echo_data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:today_echo/platform/process_restart.dart';
import 'package:today_echo/services/storage_location_service.dart';

/// 合法 SQLite 文件头（服务端校验用它判快照产物有效）。
const sqliteHeader = 'SQLite format 3';

void main() {
  late Directory temp;
  late Directory sourceRoot;
  late Directory targetRoot;
  late File pointerFile;
  late int stopCount;
  late List<String> snapshotPaths;
  // 假快照行为：默认写合法 SQLite 头文件；设为抛错模拟快照失败。
  Object? snapshotError;
  List<int> Function()? snapshotPayload;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('storage_location_test');
    sourceRoot = Directory('${temp.path}/source/TodayEcho');
    targetRoot = Directory('${temp.path}/target/TodayEcho');
    pointerFile = File('${temp.path}/pointer/data-root.json');
    stopCount = 0;
    snapshotPaths = [];
    snapshotError = null;
    snapshotPayload = null;
    // 造一个有层级的数据根：db / raw / models，含根级文件。
    File('${sourceRoot.path}/db/echo.sqlite')
      ..createSync(recursive: true)
      ..writeAsBytesSync(_fakeSqliteFile());
    File('${sourceRoot.path}/raw/a.wav')
      ..createSync(recursive: true)
      ..writeAsBytesSync(List.filled(1024, 1));
    File('${sourceRoot.path}/models/asr/big.bin')
      ..createSync(recursive: true)
      ..writeAsBytesSync(List.filled(3 * 1024 * 1024, 2));
    File('${sourceRoot.path}/state.json').writeAsStringSync('{}');
  });

  tearDown(() async {
    // 只读目录（可写性反例）测完要恢复权限才能删。
    final readonly = Directory('${temp.path}/readonly');
    if (readonly.existsSync()) {
      await readonly.delete(recursive: true);
    }
    await temp.delete(recursive: true);
  });

  /// 复制体积口径：根级 db 排除（快照产物不算复制体积）。
  final copiedBytes = 1024 + 3 * 1024 * 1024 + 2;

  StorageLocationService build({
    Future<int> Function(String path)? freeBytes,
    Future<String?> Function(String path)? createBookmark,
  }) {
    return StorageLocationService(
      currentRoot: sourceRoot,
      pointer: DataRootPointer(pointerFile),
      stopListening: () async => stopCount++,
      snapshotDatabase: (targetDbPath) async {
        if (snapshotError != null) {
          throw snapshotError!;
        }
        snapshotPaths.add(targetDbPath);
        File(targetDbPath)
            .writeAsBytesSync(snapshotPayload?.call() ?? '$sqliteHeader\x00'.codeUnits);
      },
      freeBytes: freeBytes ?? ((_) async => 1 << 40),
      createBookmark: createBookmark,
    );
  }

  group('preflight', () {
    test('健康目标 → 七项全过，条目齐全', () async {
      final report = await build().preflight(targetRoot.path);
      expect(report.allPassed, isTrue, reason: report.toString());
      expect(report.items, hasLength(7));
      expect(report.items.map((i) => i.name), [
        '路径关系',
        '目标形态',
        '目标可写',
        '源数据根存在',
        '源数据可读',
        '源数据库有效',
        '目标空间',
      ]);
    });

    test('目标是当前根的子目录 → 路径关系失败且短路（不写探针文件）', () async {
      final report = await build().preflight('${sourceRoot.path}/raw');
      expect(report.allPassed, isFalse);
      expect(report.items, hasLength(1));
      expect(report.firstFailure!.failure, PreflightFailureKind.pathRelation);
      // 短路：探针文件绝不能落进当前数据根里。
      expect(File('${sourceRoot.path}/raw/.echo_write_probe').existsSync(), isFalse);
    });

    test('目标是当前根的父目录 → 路径关系失败', () async {
      final report = await build().preflight('${temp.path}/source');
      expect(report.firstFailure!.failure, PreflightFailureKind.pathRelation);
    });

    test('目标与当前根相同（尾斜杠与 ./ 归一后）→ 路径关系失败', () async {
      expect(
        (await build().preflight('${sourceRoot.path}/')).firstFailure!.failure,
        PreflightFailureKind.pathRelation,
      );
      expect(
        (await build().preflight('${sourceRoot.path}/.')).firstFailure!.failure,
        PreflightFailureKind.pathRelation,
      );
    });

    test('目标是已存在的普通文件 → 目标形态失败', () async {
      final asFile = File('${temp.path}/target-file')..writeAsStringSync('x');
      final report = await build().preflight(asFile.path);
      expect(report.firstFailure!.failure, PreflightFailureKind.targetNotDirectory);
    });

    test('目标是符号链接 → 目标形态失败（即使指向真实目录）', () async {
      final realDir = Directory('${temp.path}/real-dir')..createSync();
      // Link.create 是异步的，必须等建完再预检（否则 typeSync 读到 notFound）。
      final link = Link('${temp.path}/dir-link');
      await link.create(realDir.path);
      final report = await build().preflight(link.path);
      expect(report.firstFailure!.failure, PreflightFailureKind.targetNotDirectory);
    });

    test('目标不存在 → 目标形态通过（可写探测会把它建出来，迁移也幂等）', () async {
      final report = await build().preflight(targetRoot.path);
      expect(targetRoot.existsSync(), isTrue);
      expect(report.items.where((i) => i.name == '目标形态').single.passed, isTrue);
    });

    test('目标不可写（只读目录）→ 目标可写失败', () async {
      final readonly = Directory('${temp.path}/readonly')..createSync();
      // 只留执行位、去掉写位。
      Process.runSync('chmod', ['555', readonly.path]);
      final report = await build().preflight('${readonly.path}/sub');
      expect(report.firstFailure!.failure, PreflightFailureKind.notWritable);
    });

    test('源数据根缺失 → 源数据根失败并短路（不到数据库与空间检查）', () async {
      final missing = StorageLocationService(
        currentRoot: Directory('${temp.path}/no-such-root'),
        pointer: DataRootPointer(pointerFile),
        stopListening: () async {},
        snapshotDatabase: (_) async {},
        freeBytes: (_) async => 1 << 40,
      );
      final report = await missing.preflight(targetRoot.path);
      expect(report.firstFailure!.failure, PreflightFailureKind.sourceInvalid);
      expect(report.items.where((i) => i.name == '源数据库有效'), isEmpty);
      expect(report.items.where((i) => i.name == '目标空间'), isEmpty);
    });

    test('源数据库损坏（无 SQLite 头）→ 源数据库失败', () async {
      File('${sourceRoot.path}/db/echo.sqlite').writeAsBytesSync(List.filled(2048, 0));
      final report = await build().preflight(targetRoot.path);
      expect(report.firstFailure!.failure, PreflightFailureKind.sourceInvalid);
      expect(report.firstFailure!.name, '源数据库有效');
    });

    test('剩余空间不足 → 目标空间失败（带字节详情）', () async {
      final report = await build(freeBytes: (_) async => 1024).preflight(targetRoot.path);
      expect(report.firstFailure!.failure, PreflightFailureKind.insufficientSpace);
      expect(report.firstFailure!.detail, contains('1024'));
    });

    test('剩余空间查询失败 / 超时 → 目标空间按「不确定」通过', () async {
      final report = await build(freeBytes: (_) async => throw StateError('df 挂了'))
          .preflight(targetRoot.path);
      expect(report.allPassed, isTrue, reason: report.toString());
    });
  });

  group('migrate', () {
    test('完整迁移：预检通过、快照落位、排除 db 复制完整、指针写入、顺序正确', () async {
      final order = <String>[];
      final progress = <int>[];
      final service = StorageLocationService(
        currentRoot: sourceRoot,
        pointer: DataRootPointer(pointerFile),
        stopListening: () async {
          stopCount++;
          order.add('stop');
        },
        snapshotDatabase: (targetDbPath) async {
          snapshotPaths.add(targetDbPath);
          order.add('snapshot');
          File(targetDbPath).writeAsBytesSync('$sqliteHeader\x00'.codeUnits);
        },
        freeBytes: (_) async => 1 << 40,
        createBookmark: (_) async => 'bm64',
      );
      await service.migrate(
        targetPath: targetRoot.path,
        onProgress: (copied, total) => progress.add(copied),
      );

      // 顺序：先停录音，再快照。
      expect(order, ['stop', 'snapshot']);
      expect(snapshotPaths.single, '${targetRoot.path}/db/$databaseFileName');

      // 复制完整性：除根级 db 外文件数一致、逐文件字节一致；源 db 的
      // 占位文件没有被拷进目标。
      List<(String, int)> treeOf(Directory root) =>
          root
              .listSync(recursive: true, followLinks: false)
              .whereType<File>()
              .map((f) => (f.path.substring(root.path.length), f.lengthSync()))
              .toList()
            ..sort((a, b) => a.$1.compareTo(b.$1));
      final sourceFiles = treeOf(sourceRoot).where((e) => !e.$1.startsWith('/db/')).toList();
      // 目标树对比同样排除根级 db（快照产物，下方单独验内容）。
      final targetFiles = treeOf(targetRoot).where((e) => !e.$1.startsWith('/db/')).toList();
      expect(targetFiles, sourceFiles);

      // 目标 db 是快照产物（非源文件拷贝）。
      final targetDb = File('${targetRoot.path}/db/$databaseFileName');
      expect(targetDb.readAsBytesSync(), '$sqliteHeader\x00'.codeUnits);

      // 进度：单调不减，最后到达复制总字节（不含 db）。
      expect(progress, isNotEmpty);
      for (var i = 1; i < progress.length; i++) {
        expect(progress[i], greaterThanOrEqualTo(progress[i - 1]));
      }
      expect(progress.last, copiedBytes);

      // 指针已写（含注入的 bookmark）。
      final pointer = DataRootPointer(pointerFile);
      final entry = await pointer.read();
      expect(entry, isNotNull);
      expect(entry!.path, targetRoot.path);
      expect(entry.bookmark, 'bm64');
      expect(stopCount, 1);
    });

    test('预检不过（空间不足）→ 迁移直接失败：未停录音、未快照、指针未写', () async {
      await expectLater(
        build(freeBytes: (_) async => 1024).migrate(targetPath: targetRoot.path),
        throwsA(
          isA<StorageMigrationException>().having((e) => e.reason, 'reason', contains('迁移前检查未通过')),
        ),
      );
      expect(stopCount, 0);
      expect(snapshotPaths, isEmpty);
      expect(pointerFile.existsSync(), isFalse);
    });

    test('预检不过（目标是文件）→ 迁移直接失败，指针未写', () async {
      final asFile = File('${temp.path}/target-file')..writeAsStringSync('x');
      await expectLater(
        build().migrate(targetPath: asFile.path),
        throwsA(isA<StorageMigrationException>()),
      );
      expect(pointerFile.existsSync(), isFalse);
    });

    test('快照失败（数据库层抛错）→ 异常且指针未写', () async {
      snapshotError = StateError('VACUUM INTO 失败');

      await expectLater(
        build().migrate(targetPath: targetRoot.path),
        throwsA(isA<StorageMigrationException>()),
      );

      expect(pointerFile.existsSync(), isFalse);
      // 旧数据未动。
      expect(File('${sourceRoot.path}/db/echo.sqlite').existsSync(), isTrue);
      expect(stopCount, 1);
    });

    test('快照产物不是合法 SQLite（校验）→ 异常且指针未写', () async {
      snapshotPayload = () => List.filled(64, 0);

      await expectLater(
        build().migrate(targetPath: targetRoot.path),
        throwsA(isA<StorageMigrationException>()),
      );

      expect(pointerFile.existsSync(), isFalse);
    });

    test('停录音后空间被别的进程吃掉（二次复核）→ 快照前失败、指针未写', () async {
      // 预检（第 1 次）空间充足；停录音后复核（第 2 次）已被别的进程吃掉。
      var calls = 0;
      final service = StorageLocationService(
        currentRoot: sourceRoot,
        pointer: DataRootPointer(pointerFile),
        stopListening: () async => stopCount++,
        snapshotDatabase: (_) async {},
        freeBytes: (_) async => ++calls == 1 ? 1 << 40 : 1024,
      );
      await expectLater(
        service.migrate(targetPath: targetRoot.path),
        throwsA(
          isA<StorageMigrationException>().having((e) => e.reason, 'reason', contains('剩余空间不足')),
        ),
      );
      expect(stopCount, 1); // 已停录音
      expect(snapshotPaths, isEmpty); // 但还没动数据库
      expect(pointerFile.existsSync(), isFalse);
    });

    test('bookmark 创建失败（返回 null）不阻断迁移，指针照写', () async {
      await build(createBookmark: (_) async => null).migrate(targetPath: targetRoot.path);
      final entry = await DataRootPointer(pointerFile).read();
      expect(entry, isNotNull);
      expect(entry!.bookmark, isNull);
    });
  });

  group('switchOnly', () {
    test('只写指针：不停录音、不快照、不复制', () async {
      await build().switchOnly(targetPath: targetRoot.path);

      // 目标根尚未创建（仅切换不迁移），read() 的容错会当它不存在——
      // 直接断言指针文件内容。
      final json = await pointerFile.readAsString();
      expect(json, contains('"path": "${targetRoot.path}"'));
      expect(stopCount, 0);
      expect(snapshotPaths, isEmpty);
      expect(targetRoot.existsSync(), isFalse);
    });

    test('目标是已存在的文件 → 拒绝（启动解析会静默回退默认位置）', () async {
      final asFile = File('${temp.path}/target-file')..writeAsStringSync('x');
      await expectLater(
        build().switchOnly(targetPath: asFile.path),
        throwsA(isA<StorageMigrationException>()),
      );
      expect(pointerFile.existsSync(), isFalse);
    });

    test('目标是符号链接 → 拒绝', () async {
      final realDir = Directory('${temp.path}/real-dir')..createSync();
      final link = Link('${temp.path}/dir-link');
      await link.create(realDir.path);
      await expectLater(
        build().switchOnly(targetPath: link.path),
        throwsA(isA<StorageMigrationException>()),
      );
      expect(pointerFile.existsSync(), isFalse);
    });
  });

  group('路径关系校验（防自嵌套）', () {
    test('migrate 直调子目录目标 → 抛异常、指针未写、未停录音未快照', () async {
      await expectLater(
        build().migrate(targetPath: '${sourceRoot.path}/x'),
        throwsA(isA<StorageMigrationException>()),
      );

      expect(pointerFile.existsSync(), isFalse);
      expect(stopCount, 0);
      expect(snapshotPaths, isEmpty);
    });

    test('switchOnly 子目录目标 → 抛异常且指针未写', () async {
      await expectLater(
        build().switchOnly(targetPath: '${sourceRoot.path}/x'),
        throwsA(isA<StorageMigrationException>()),
      );

      expect(pointerFile.existsSync(), isFalse);
    });

    test('写指针失败（bookmark 通道抛错）→ 包装为 StorageMigrationException，指针未写', () async {
      await expectLater(
        build(createBookmark: (_) async => throw StateError('bookmark 通道炸了'))
            .migrate(targetPath: targetRoot.path),
        throwsA(isA<StorageMigrationException>()),
      );

      expect(pointerFile.existsSync(), isFalse);
      // 复制本身已成功（目标树已建出），但语义上迁移未完成。
      expect(targetRoot.existsSync(), isTrue);
    });
  });

  group('macAppBundlePath', () {
    test('从可执行路径向上找 .app bundle', () {
      expect(
        macAppBundlePath('/Applications/TodayEcho.app/Contents/MacOS/today_echo'),
        '/Applications/TodayEcho.app',
      );
    });

    test('不在 .app 内返回 null', () {
      expect(macAppBundlePath('/usr/bin/ls'), isNull);
      expect(macAppBundlePath('/'), isNull);
    });
  });
}

/// 造一份带真 SQLite 头的假库文件（头 + NUL + 填充）。
List<int> _fakeSqliteFile() {
  final bytes = List<int>.filled(2048, 7);
  final header = '$sqliteHeader\x00'.codeUnits;
  bytes.setRange(0, header.length, header);
  return bytes;
}
