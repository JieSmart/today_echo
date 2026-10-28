/// StorageLocationService（数据存储位置服务）测试。
///
/// 用临时目录构造假数据根，验证：快照调用、复制完整性（排除 db）、进度
/// 回调、失败时不写指针、空间与可写校验。数据库快照用写假 SQLite 文件的
/// 假回调，不涉及真实 drift。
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
      ..writeAsBytesSync(List.filled(2048, 7));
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

  /// 复制体积口径：根级 db 排除（快照产物不算复制体积）。
  final copiedBytes = 1024 + 3 * 1024 * 1024 + 2;

  group('validate', () {
    test('可写且空间充足 → StorageTargetOk，携带现数据根占用（含 db）', () async {
      final check = await build().validate(targetRoot.path);
      expect(check, isA<StorageTargetOk>());
      expect((check as StorageTargetOk).currentBytes, 2048 + copiedBytes);
    });

    test('剩余空间不足 → StorageTargetInsufficientSpace', () async {
      final check = await build(freeBytes: (_) async => 1024).validate(targetRoot.path);
      expect(check, isA<StorageTargetInsufficientSpace>());
      final insufficient = check as StorageTargetInsufficientSpace;
      expect(insufficient.neededBytes, greaterThan(insufficient.freeBytes));
    });

    test('剩余空间查询失败时跳过空间校验（可写即放行）', () async {
      final check = await build(freeBytes: (_) async => throw StateError('df 挂了'))
          .validate(targetRoot.path);
      expect(check, isA<StorageTargetOk>());
    });

    test('目标不可写（只读目录）→ StorageTargetNotWritable', () async {
      final readonly = Directory('${temp.path}/readonly')..createSync();
      // 只留执行位、去掉写位。
      Process.runSync('chmod', ['555', readonly.path]);
      final check = await build().validate('${readonly.path}/sub');
      expect(check, isA<StorageTargetNotWritable>());
    });
  });

  group('migrate', () {
    test('完整迁移：快照落位、排除 db 复制完整、指针写入、顺序正确', () async {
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
  });

  group('路径关系校验（防自嵌套）', () {
    test('目标是当前根的子目录 → StorageTargetInvalid', () async {
      final check = await build().validate('${sourceRoot.path}/raw');
      expect(check, isA<StorageTargetInvalid>());
      expect((check as StorageTargetInvalid).reason, isNotEmpty);
    });

    test('目标是当前根的父目录 → StorageTargetInvalid', () async {
      final check = await build().validate('${temp.path}/source');
      expect(check, isA<StorageTargetInvalid>());
    });

    test('目标与当前根相同（尾斜杠与 ./ 归一后）→ StorageTargetInvalid', () async {
      expect(await build().validate('${sourceRoot.path}/'), isA<StorageTargetInvalid>());
      expect(await build().validate('${sourceRoot.path}/.'), isA<StorageTargetInvalid>());
    });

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
