/// EchoPaths 与 DiskSpace 测试。
library;

import 'dart:io';

import 'package:echo_data/echo_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('EchoPaths', () {
    late Directory temp;

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('echo_paths_test');
    });
    tearDown(() => temp.delete(recursive: true));

    test('ensure() 创建全部子目录', () async {
      final paths = EchoPaths(Directory('${temp.path}/TodayEcho'));
      await paths.ensure();

      expect(paths.root.existsSync(), isTrue);
      for (final dir in [
        paths.raw,
        paths.denoised,
        paths.summaries,
        paths.models,
        paths.db,
        paths.crashes,
        paths.logs,
      ]) {
        expect(dir.existsSync(), isTrue, reason: '${dir.path} 未创建');
      }
      expect(paths.dbFile.path, endsWith('db/echo.sqlite'));
      expect(paths.nativeLogFile.path, endsWith('logs/native.log'));
      expect(paths.appLogFile.path, endsWith('logs/app.log'));
      expect(paths.serviceLogFile.path, endsWith('logs/app.service.log'));
      expect(paths.reportConfigFile.path, endsWith('config/report.json'));
    });

    test('ensure() 幂等，可重复调用', () async {
      final paths = EchoPaths(Directory('${temp.path}/TodayEcho'));
      await paths.ensure();
      await paths.ensure();

      expect(paths.raw.existsSync(), isTrue);
    });

    test('子目录位于根目录之下', () {
      final paths = EchoPaths(Directory('/tmp/root'));
      expect(paths.raw.path, '/tmp/root/raw');
      expect(paths.denoised.path, '/tmp/root/denoised');
      expect(paths.summaries.path, '/tmp/root/summaries');
      expect(paths.models.path, '/tmp/root/models');
      expect(paths.db.path, '/tmp/root/db');
    });
  });

  group('DfDiskSpace', () {
    test('解析注入的 df 输出', () async {
      final disk = DfDiskSpace(
        runProcess: (cmd, args) async {
          expect(cmd, 'df');
          expect(args, ['-k', '/tmp']);
          return ProcessResult(0, 0, '''
Filesystem     1024-blocks      Used Available Capacity iused ifree %iused  Mounted on
/dev/disk3s1   4943847952 412345678 4531502274    84%      10    10    0%   /
''', '');
        },
      );

      // 4531502274 KiB * 1024 = 4640258328576 字节。
      expect(await disk.freeBytes('/tmp'), 4531502274 * 1024);
    });

    test('df 失败时抛出 StateError', () async {
      final disk = DfDiskSpace(
        runProcess: (_, _) async => ProcessResult(0, 1, '', 'df: no such file'),
      );

      await expectLater(disk.freeBytes('/nope'), throwsStateError);
    });

    test('输出不足两行时抛出格式异常', () async {
      final disk = DfDiskSpace(runProcess: (_, _) async => ProcessResult(0, 0, 'Filesystem\n', ''));
      await expectLater(disk.freeBytes('/'), throwsStateError);
    });

    test('数据行列数不足时抛出格式异常', () async {
      final disk = DfDiskSpace(
        runProcess: (_, _) async =>
            ProcessResult(0, 0, 'Filesystem 1024-blocks Used\n/dev/x 1 2\n', ''),
      );
      await expectLater(disk.freeBytes('/'), throwsStateError);
    });

    test('第 4 列非数字时抛出格式异常', () async {
      final disk = DfDiskSpace(
        runProcess: (_, _) async => ProcessResult(
          0,
          0,
          'Filesystem 1024-blocks Used Available Capacity Mounted on\n/dev/x 1 2 N/A 5% /\n',
          '',
        ),
      );
      await expectLater(disk.freeBytes('/'), throwsStateError);
    });

    test('macOS 宿主机上返回大于 0 的剩余空间', () async {
      final disk = DfDiskSpace();
      final free = await disk.freeBytes(Directory.systemTemp.path);
      expect(free, greaterThan(0));
    }, skip: !Platform.isMacOS && !Platform.isLinux ? '仅桌面平台' : null);
  });
}
