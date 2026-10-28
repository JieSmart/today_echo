/// StorageLocationService（数据存储位置服务）测试。
///
/// 用临时目录构造假数据根，验证：预检七项（路径关系 / 目标形态 / 可写 /
/// 源数据根 / 源可读 / 源数据库 / 空间）、快照调用、复制完整性（排除 db）、
/// 进度回调、失败时不写指针。数据库快照用写假 SQLite 文件的假回调，不涉及
/// 真实 drift（真库实证见 echo_data 的 vacuum_into_test）。
library;

import 'dart:async';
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
    test('健康目标 → 八项全过，条目齐全', () async {
      final report = await build().preflight(targetRoot.path);
      expect(report.allPassed, isTrue, reason: report.toString());
      expect(report.items, hasLength(8));
      expect(report.items.map((i) => i.name), [
        '路径关系',
        '目标形态',
        '目标为空',
        '目标可写',
        '源数据根存在',
        '源数据可读',
        '源数据库有效',
        '目标空间',
      ]);
    });

    test('目标是不存在的深层路径 → 目标为空放行（迁移时创建）', () async {
      final report = await build().preflight('${temp.path}/brand/new/deep');
      expect(report.allPassed, isTrue, reason: report.toString());
    });

    test('目标只有 macOS 系统元数据（.DS_Store 等）→ 通过（Finder 自动生成，不算内容）', () async {
      final junky = Directory('${temp.path}/junky-target')..createSync();
      File('${junky.path}/.DS_Store').writeAsStringSync('x');
      File('${junky.path}/._apple-double').writeAsStringSync('x');
      File('${junky.path}/.localized').writeAsStringSync('x');
      final report = await build().preflight(junky.path);
      expect(report.allPassed, isTrue, reason: report.toString());
    });

    test('目标有真实文件 → 目标为空失败，失败详情列出挡路的文件名', () async {
      final dirty = Directory('${temp.path}/dirty-target')..createSync();
      File('${dirty.path}/.DS_Store').writeAsStringSync('x'); // 应被忽略
      File('${dirty.path}/notes.txt').writeAsStringSync('x');
      final report = await build().preflight(dirty.path);
      expect(report.firstFailure!.failure, PreflightFailureKind.targetNotEmpty);
      expect(report.firstFailure!.name, '目标为空');
      expect(report.firstFailure!.detail, contains('notes.txt'));
      expect(report.firstFailure!.detail, isNot(contains('.DS_Store')));
      // 该项失败仍有副作用风险，探针不能已经落进去（短路无关，顺序在先）。
      expect(File('${dirty.path}/.echo_write_probe').existsSync(), isFalse);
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

    test('目标是已存在的普通文件 → 目标形态失败并短路（探针绝不写进其父目录）', () async {
      final asFile = File('${temp.path}/target-file')..writeAsStringSync('x');
      final report = await build().preflight(asFile.path);
      expect(report.firstFailure!.failure, PreflightFailureKind.targetNotDirectory);
      expect(report.items, hasLength(2)); // 路径关系 + 目标形态，即返
      expect(File('${temp.path}/.echo_write_probe').existsSync(), isFalse);
    });

    test('目标是符号链接 → 目标形态失败（即使指向真实目录）', () async {
      final realDir = Directory('${temp.path}/real-dir')..createSync();
      // Link.create 是异步的，必须等建完再预检（否则 typeSync 读到 notFound）。
      final link = Link('${temp.path}/dir-link');
      await link.create(realDir.path);
      final report = await build().preflight(link.path);
      expect(report.firstFailure!.failure, PreflightFailureKind.targetNotDirectory);
      // 短路：探针绝不穿过符号链接写进真实目录。
      expect(File('${realDir.path}/.echo_write_probe').existsSync(), isFalse);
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

    test('目标根部有名为 db 的普通文件 → 目标为空失败（豁免只限目录）', () async {
      targetRoot.createSync(recursive: true);
      File('${targetRoot.path}/db').writeAsStringSync('not a dir');
      final report = await build().preflight(targetRoot.path);
      expect(report.firstFailure!.failure, PreflightFailureKind.targetNotEmpty);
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
      final phases = <MigrationPhase>[];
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
        onPhase: phases.add,
        onProgress: (copied, total) => progress.add(copied),
      );

      // 顺序：先停录音，再快照。
      expect(order, ['stop', 'snapshot']);
      expect(snapshotPaths.single, '${targetRoot.path}/db/$databaseFileName');

      // 阶段回调：六个阶段齐全、先后有序。
      expect(phases, [
        MigrationPhase.preflight,
        MigrationPhase.stopRecording,
        MigrationPhase.snapshot,
        MigrationPhase.copy,
        MigrationPhase.verify,
        MigrationPhase.pointer,
      ]);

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

    test('onProgress 捕获不可发送对象也能迁移——isolate 闭包上下文隔离回归', () async {
      // 真机实录（2026-10-28）：UI 的 onProgress 闭包捕获 ValueNotifier
      //（监听链挂着 WidgetsBinding 的 _AsyncCompleter，不可跨 isolate 发送），
      // 而 _copyTree 里求总量闭包与 port.listen 闭包共享函数上下文，被
      // 连坐后 Isolate.spawn 抛 unsendable，迁移未开始就失败。回归口径：
      // onProgress 捕获同样不可发送的 Completer 时，迁移仍须完整成功。
      final probe = Completer<void>();
      await build().migrate(
        targetPath: targetRoot.path,
        onProgress: (copied, total) {
          if (!probe.isCompleted) {
            probe.complete();
          }
        },
      );
      expect(probe.isCompleted, isTrue);
      expect(pointerFile.existsSync(), isTrue);
    });

    test('源与目标都带 Finder 元数据（.DS_Store）→ 预检与体积对账同口径忽略', () async {
      // Finder 会往任何打开过的文件夹塞 .DS_Store：源树有它（计入体积的
      // 口径必须与目标侧一致），目标也残留它——否则迁移后校验必然体积不齐。
      File('${sourceRoot.path}/.DS_Store').writeAsStringSync('finder-junk');
      targetRoot.createSync(recursive: true);
      File('${targetRoot.path}/.DS_Store').writeAsStringSync('finder-junk-too');
      await build().migrate(targetPath: targetRoot.path);
      final entry = await DataRootPointer(pointerFile).read();
      expect(entry, isNotNull);
      expect(entry!.path, targetRoot.path);
    });

    test('预检不过（空间不足）→ 迁移直接失败：未停录音、未快照、指针未写', () async {
      final phases = <MigrationPhase>[];
      await expectLater(
        build(freeBytes: (_) async => 1024)
            .migrate(targetPath: targetRoot.path, onPhase: phases.add),
        throwsA(
          isA<StorageMigrationException>().having((e) => e.reason, 'reason', contains('迁移前检查未通过')),
        ),
      );
      // 失败发生在预检阶段：阶段只报到 preflight，后续阶段没有开始。
      expect(phases, [MigrationPhase.preflight]);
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

  group('对抗性场景：目标目录与时间窗', () {
    test('目标目录已含无关数据 → 预检「目标为空」即拒，未动磁盘、未污染目标', () async {
      // 曾经的缺陷：预检不查目标非空，复制跑完才在校验环节发现体积不符，
      // 用户目录被塞进一份完整副本。现在第八项预检直接拦截。
      Directory('${targetRoot.path}/other').createSync(recursive: true);
      File('${targetRoot.path}/other/leftover.bin').writeAsBytesSync(List.filled(4096, 9));

      await expectLater(
        build().migrate(targetPath: targetRoot.path),
        throwsA(
          isA<StorageMigrationException>().having((e) => e.reason, 'reason', contains('目标目录不是空的')),
        ),
      );
      expect(pointerFile.existsSync(), isFalse);
      expect(stopCount, 0); // 预检不过：连录音都没停。
      expect(snapshotPaths, isEmpty);
      // 目标未被污染：只有用户原有文件，没有源数据副本。
      expect(File('${targetRoot.path}/other/leftover.bin').existsSync(), isTrue);
      expect(File('${targetRoot.path}/raw/a.wav').existsSync(), isFalse);
      // 源数据完好。
      expect(File('${sourceRoot.path}/db/echo.sqlite').existsSync(), isTrue);
      expect(File('${sourceRoot.path}/raw/a.wav').lengthSync(), 1024);
    });

    test('大小写不敏感卷上，父目录的大小写变体路径 → 真实路径关系校验拒绝', () async {
      // macOS 默认 APFS 大小写不敏感：`${temp}/SOURCE` 与 `${temp}/source`
      // 是同一个物理目录。曾经的缺陷：词法关系校验识别不出，迁移把整棵
      // 数据树倒进父目录后才在校验环节失败（用户目录被污染）。现在关系
      // 校验按真实路径口径（resolveSymbolicLinksSync 折回真实大小写），
      // 预检直接拒绝。
      Directory('${temp.path}/CaseProbe').createSync();
      if (!Directory('${temp.path}/caseprobe').existsSync()) {
        // 大小写敏感文件系统：两路径互不相干，此场景不成立，跳过。
        return;
      }
      final parentVariant = '${temp.path}/SOURCE'; // 物理上 = source 父目录

      final report = await build().preflight(parentVariant);
      expect(report.firstFailure!.failure, PreflightFailureKind.pathRelation);

      await expectLater(
        build().migrate(targetPath: parentVariant),
        throwsA(isA<StorageMigrationException>()),
      );
      expect(pointerFile.existsSync(), isFalse);
      // 源数据完好，父目录也没有被倒进任何东西。
      expect(File('${sourceRoot.path}/raw/a.wav').lengthSync(), 1024);
      expect(File('${temp.path}/source/raw').existsSync(), isFalse);
      expect(File('${temp.path}/source/db').existsSync(), isFalse);
    });

    test('大小写不敏感卷上，当前根自身的大小写变体 → 真实路径关系校验拒绝，源数据完好', () async {
      // 同一物理目录的另一拼法（同一 inode）：曾经的缺陷是复制目标与源为
      // 同一文件、_copyFileSync 先截断再读会把源清零（实机被 VACUUM INTO
      // 的「目标不得已存在」挡在快照一步）。现在关系校验按真实路径口径，
      // 预检直接拒绝。
      Directory('${temp.path}/CaseProbe').createSync();
      if (!Directory('${temp.path}/caseprobe').existsSync()) {
        return;
      }
      final selfVariant = '${temp.path}/source/TODAYECHO'; // 物理上 = 当前根

      final report = await build().preflight(selfVariant);
      expect(report.firstFailure!.failure, PreflightFailureKind.pathRelation);

      await expectLater(
        build().migrate(targetPath: selfVariant),
        throwsA(isA<StorageMigrationException>()),
      );
      expect(pointerFile.existsSync(), isFalse);
      // 源文件完好无损。
      expect(File('${sourceRoot.path}/raw/a.wav').lengthSync(), 1024);
      expect(File('${sourceRoot.path}/state.json').lengthSync(), 2);
    });

    test('复制期间源文件被追加（收尾中的片段仍在写）→ 校验失败、指针未写、源文件完好', () async {
      // 迁移只停录音，收尾中的片段仍可能追加写 WAV。造 64MB 大文件拉长复制
      // 窗口：首个进度（4MB，尚剩约 60MB）到达时向该文件追加 100 字节——
      // 追加不截断（与录音追加写同型），顺序读的复制 isolate 会读到新字节，
      // 复制产物体积必然超出预统计。此处时序是确定的：消息送达时复制远未
      // 到文件尾。
      final big = File('${sourceRoot.path}/models/asr/big.bin')
        ..writeAsBytesSync(List.filled(64 * 1024 * 1024, 3));
      var firstProgress = true;
      await expectLater(
        build().migrate(
          targetPath: targetRoot.path,
          onProgress: (copied, total) {
            if (firstProgress) {
              firstProgress = false;
              final handle = big.openSync(mode: FileMode.append);
              try {
                handle.writeFromSync(List.filled(100, 4));
              } finally {
                handle.closeSync();
              }
            }
          },
        ),
        throwsA(
          isA<StorageMigrationException>().having((e) => e.reason, 'reason', contains('体积不一致')),
        ),
      );
      expect(pointerFile.existsSync(), isFalse);
      // 源文件只是变大，没有被截断。
      expect(big.lengthSync(), 64 * 1024 * 1024 + 100);
    });

    test('复制中途目标变不可写（盘满 / 权限变化）→ 复制失败上报、指针未写、源完好', () async {
      // 在假快照回调里 chmod 目标根：复制必然发生在快照之后，「中途」是
      // 确定的（预检时目标仍为空，不与「目标为空」预检冲突）。
      final service = StorageLocationService(
        currentRoot: sourceRoot,
        pointer: DataRootPointer(pointerFile),
        stopListening: () async {},
        snapshotDatabase: (targetDbPath) async {
          File(targetDbPath).writeAsBytesSync('$sqliteHeader\x00'.codeUnits);
          Process.runSync('chmod', ['555', targetRoot.path]);
        },
        freeBytes: (_) async => 1 << 40,
      );
      try {
        await expectLater(
          service.migrate(targetPath: targetRoot.path),
          throwsA(
            isA<StorageMigrationException>().having((e) => e.reason, 'reason', contains('复制失败')),
          ),
        );
        expect(pointerFile.existsSync(), isFalse);
        expect(File('${sourceRoot.path}/raw/a.wav').lengthSync(), 1024);
      } finally {
        Process.runSync('chmod', ['755', targetRoot.path]);
      }
    });

    test('失败后重试同一目标：残留不阻塞，重试成功且指针最终写入', () async {
      snapshotError = StateError('首次快照失败');
      await expectLater(
        build().migrate(targetPath: targetRoot.path),
        throwsA(isA<StorageMigrationException>()),
      );
      expect(pointerFile.existsSync(), isFalse);
      snapshotError = null;
      await build().migrate(targetPath: targetRoot.path);
      final entry = await DataRootPointer(pointerFile).read();
      expect(entry!.path, targetRoot.path);
    });

    test('停录音失败 → 异常原样向上抛（不包装），指针未写、未快照', () async {
      final service = StorageLocationService(
        currentRoot: sourceRoot,
        pointer: DataRootPointer(pointerFile),
        stopListening: () async => throw StateError('引擎卡住'),
        snapshotDatabase: (_) async {},
        freeBytes: (_) async => 1 << 40,
      );
      await expectLater(service.migrate(targetPath: targetRoot.path), throwsA(isA<StateError>()));
      expect(snapshotPaths, isEmpty);
      expect(pointerFile.existsSync(), isFalse);
    });

    test('源只有 db（无其他文件）→ 迁移成功，onProgress 零次（总量为 0）', () async {
      final bare = Directory('${temp.path}/bare');
      File('${bare.path}/db/echo.sqlite')
        ..createSync(recursive: true)
        ..writeAsBytesSync(_fakeSqliteFile());
      final progress = <int>[];
      final service = StorageLocationService(
        currentRoot: bare,
        pointer: DataRootPointer(pointerFile),
        stopListening: () async {},
        snapshotDatabase: (targetDbPath) async {
          snapshotPaths.add(targetDbPath);
          File(targetDbPath).writeAsBytesSync('$sqliteHeader\x00'.codeUnits);
        },
        freeBytes: (_) async => 1 << 40,
      );
      await service.migrate(
        targetPath: targetRoot.path,
        onProgress: (copied, total) {
          progress.add(copied);
        },
      );
      expect(progress, isEmpty);
      expect(File('${targetRoot.path}/db/echo.sqlite').existsSync(), isTrue);
      expect((await DataRootPointer(pointerFile).read())!.path, targetRoot.path);
    });
  });

  group('对抗性场景：预检盲区与仅切换', () {
    test('源数据库文件缺失（db 目录在但 echo.sqlite 没有）→ 源数据库有效失败', () async {
      File('${sourceRoot.path}/db/echo.sqlite').deleteSync();
      final report = await build().preflight(targetRoot.path);
      expect(report.firstFailure!.failure, PreflightFailureKind.sourceInvalid);
      expect(report.firstFailure!.name, '源数据库有效');
    });

    test('剩余空间恰好等于源占用 → 目标空间通过（等号边界放行）', () async {
      final needed = await build().currentBytes();
      final report = await build(freeBytes: (_) async => needed).preflight(targetRoot.path);
      expect(report.allPassed, isTrue, reason: report.toString());
    });

    test('预检通过后目标目录不留探针残痕', () async {
      await build().preflight(targetRoot.path);
      expect(File('${targetRoot.path}/.echo_write_probe').existsSync(), isFalse);
    });

    test('switchOnly 到不可写的已存在目录 → 拒绝（启动 ensure() 要在其下建目录）', () async {
      final readonly = Directory('${temp.path}/readonly-target')..createSync();
      Process.runSync('chmod', ['555', readonly.path]);
      try {
        await expectLater(
          build().switchOnly(targetPath: readonly.path),
          throwsA(
            isA<StorageMigrationException>().having((e) => e.reason, 'reason', contains('目录不可写')),
          ),
        );
        expect(pointerFile.existsSync(), isFalse);
      } finally {
        Process.runSync('chmod', ['755', readonly.path]);
      }
    });

    test('switchOnly 到不存在但祖先只读的路径 → 拒绝（探最近的已存在祖先）', () async {
      final readonly = Directory('${temp.path}/readonly-parent')..createSync();
      Process.runSync('chmod', ['555', readonly.path]);
      try {
        await expectLater(
          build().switchOnly(targetPath: '${readonly.path}/sub'),
          throwsA(isA<StorageMigrationException>()),
        );
        expect(pointerFile.existsSync(), isFalse);
      } finally {
        Process.runSync('chmod', ['755', readonly.path]);
      }
    });

    test('switchOnly 到 / → 拒绝（根目录包含当前数据目录，关系校验兜住）', () async {
      await expectLater(
        build().switchOnly(targetPath: '/'),
        throwsA(isA<StorageMigrationException>()),
      );
      expect(pointerFile.existsSync(), isFalse);
    });

    test('switchOnly 到系统目录（/Volumes）→ 拒绝（探针写不进）', () async {
      // /Volumes 不含临时数据根，词法关系校验放行；但可写性探针写不进
      // root 属主的系统目录 → 拒绝。指针指向这类目录曾让重启后 ensure()
      // 失败、应用起不来。
      await expectLater(
        build().switchOnly(targetPath: '/Volumes'),
        throwsA(
          isA<StorageMigrationException>().having((e) => e.reason, 'reason', contains('目录不可写')),
        ),
      );
      expect(pointerFile.existsSync(), isFalse);
    });

    test('switchOnly 到相对路径 → 拒绝（启动解析相对进程 CWD，指针等于没写）', () async {
      await expectLater(
        build().switchOnly(targetPath: 'somewhere/else'),
        throwsA(
          isA<StorageMigrationException>().having((e) => e.reason, 'reason', contains('绝对路径')),
        ),
      );
      expect(pointerFile.existsSync(), isFalse);
    });

    test('switchOnly 到最近一次切换的新根内部 → 拒绝（指针目标二次把关）', () async {
      // 关系校验除对照启动时的 currentRoot，还对照本会话最近一次写入指针
      // 的数据根：先迁移到 B，再切到 B 的子目录曾让重启后数据根套在真正
      // 数据根的子目录里，用户界面「数据全丢了」（数据未删）。
      final newRoot = Directory('${temp.path}/new-root')..createSync();
      final service = build(); // 同一实例：指针目标记录在本会话的实例上。
      await service.migrate(targetPath: newRoot.path);
      await expectLater(
        service.switchOnly(targetPath: '${newRoot.path}/raw'),
        throwsA(
          isA<StorageMigrationException>().having(
            (e) => e.reason,
            'reason',
            contains('最近一次切换的数据目录'),
          ),
        ),
      );
      // 指针保持指向 newRoot。
      final entry = await DataRootPointer(pointerFile).read();
      expect(entry!.path, newRoot.path);
    });

    test('switchOnly 连续两次到不同合法目录 → 指针为最新一次', () async {
      final a = Directory('${temp.path}/switch-a')..createSync();
      final b = Directory('${temp.path}/switch-b')..createSync();
      await build().switchOnly(targetPath: a.path);
      await build().switchOnly(targetPath: b.path);
      expect((await DataRootPointer(pointerFile).read())!.path, b.path);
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
