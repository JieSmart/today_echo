/// 更新包安装器测试：macOS 注入进程 runner，Android 用 MethodChannel 假实现；
/// 断言的是「真正的文件校验 / 进程参数 / 异常上抛」，不是方法调用次数。
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/platform/update_installer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('update_installer_test');
  });

  tearDown(() async {
    if (temp.existsSync()) {
      // 权限测试可能把文件改成 000，先恢复可删。
      for (final entity in temp.listSync()) {
        if (entity is File) {
          try {
            await Process.run('/bin/chmod', <String>['600', entity.path]);
          } on ProcessException {
            // 非 POSIX 环境忽略。
          }
        }
      }
      await temp.delete(recursive: true);
    }
  });

  File createInstallerFile(String name, {List<int> bytes = const [1, 2, 3, 4]}) {
    final file = File('${temp.path}/$name')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes);
    return file;
  }

  group('MacosUpdateInstaller', () {
    test('open 成功：参数指向安装包，install 正常返回', () async {
      final file = createInstallerFile('today_echo.dmg');
      String? executable;
      List<String>? arguments;

      final installer = MacosUpdateInstaller(
        runProcess: (exe, args) async {
          executable = exe;
          arguments = args;
          return ProcessResult(1, 0, '', '');
        },
      );

      await installer.install(file.path);

      expect(executable, '/usr/bin/open');
      expect(arguments, [file.path]);
    });

    test('open 非 0 退出：抛 StateError，带 exit code 与 stderr', () async {
      final file = createInstallerFile('today_echo.dmg');
      final installer = MacosUpdateInstaller(
        runProcess: (_, _) async => ProcessResult(1, 3, '', 'no such application'),
      );

      await expectLater(
        installer.install(file.path),
        throwsA(
          isA<StateError>()
              .having((e) => e.message, 'message', contains('open exit 3'))
              .having((e) => e.message, 'message', contains('no such application')),
        ),
      );
    });

    test('安装包不存在：抛 StateError，且不启动 open', () async {
      var opened = false;
      final installer = MacosUpdateInstaller(
        runProcess: (_, _) async {
          opened = true;
          return ProcessResult(1, 0, '', '');
        },
      );

      await expectLater(
        installer.install('${temp.path}/missing.dmg'),
        throwsA(isA<StateError>().having((e) => e.message, 'message', contains('安装包不存在'))),
      );
      expect(opened, isFalse);
    });

    test('路径不是普通文件：抛 StateError，且不启动 open', () async {
      final dir = Directory('${temp.path}/not-a-file')..createSync();
      var opened = false;
      final installer = MacosUpdateInstaller(
        runProcess: (_, _) async {
          opened = true;
          return ProcessResult(1, 0, '', '');
        },
      );

      await expectLater(
        installer.install(dir.path),
        throwsA(isA<StateError>().having((e) => e.message, 'message', contains('不是普通文件'))),
      );
      expect(opened, isFalse);
    });

    test('安装包权限拒绝（不可读）：抛 StateError，且不启动 open', () async {
      final file = createInstallerFile('locked.dmg');
      final chmod = await Process.run('/bin/chmod', <String>['000', file.path]);
      expect(chmod.exitCode, 0, reason: '${chmod.stderr}');
      var opened = false;
      final installer = MacosUpdateInstaller(
        runProcess: (_, _) async {
          opened = true;
          return ProcessResult(1, 0, '', '');
        },
      );

      await expectLater(
        installer.install(file.path),
        throwsA(isA<StateError>().having((e) => e.message, 'message', contains('安装包不可读'))),
      );
      expect(opened, isFalse);
    });

    test('open 启动抛错（ProcessException）：包装为可展示的 StateError', () async {
      final file = createInstallerFile('today_echo.dmg');
      final installer = MacosUpdateInstaller(
        runProcess: (_, _) async =>
            throw const ProcessException('/usr/bin/open', ['x'], 'Permission denied', 13),
      );

      await expectLater(
        installer.install(file.path),
        throwsA(
          isA<StateError>()
              .having((e) => e.message, 'message', contains('无法启动 open'))
              .having((e) => e.message, 'message', contains('Permission denied')),
        ),
      );
    });

    test('canInstall 恒 true，权限设置无操作', () async {
      const installer = MacosUpdateInstaller();
      expect(await installer.canInstall(), isTrue);
      await installer.openInstallPermissionSettings();
    });
  });

  group('AndroidUpdateInstaller', () {
    const channel = MethodChannel('cn.jiedev.today_echo/platform');

    void mockChannel(Future<Object?> Function(MethodCall call) handler) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        handler,
      );
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
    }

    test('install 把真实存在的 APK 路径交给原生安装器', () async {
      final apk = createInstallerFile('today_echo.apk');
      MethodCall? received;
      mockChannel((call) async {
        received = call;
        return null;
      });

      await const AndroidUpdateInstaller().install(apk.path);

      expect(received?.method, 'installApk');
      expect(received?.arguments, <String, Object?>{'path': apk.path});
    });

    test('安装包不存在：抛 StateError，不调用原生通道', () async {
      var called = false;
      mockChannel((call) async {
        called = true;
        return null;
      });

      await expectLater(
        const AndroidUpdateInstaller().install('${temp.path}/missing.apk'),
        throwsA(isA<StateError>().having((e) => e.message, 'message', contains('安装包不存在'))),
      );
      expect(called, isFalse);
    });

    test('原生安装器报错：PlatformException 原样上抛给 controller', () async {
      final apk = createInstallerFile('today_echo.apk');
      mockChannel((call) async {
        throw PlatformException(code: 'install_failed', message: '解析包时出现问题');
      });

      await expectLater(
        const AndroidUpdateInstaller().install(apk.path),
        throwsA(
          isA<PlatformException>()
              .having((e) => e.code, 'code', 'install_failed')
              .having((e) => e.message, 'message', contains('解析包')),
        ),
      );
    });

    test('canInstall：原生 true/false/null 分别映射为 true/false/true', () async {
      final answers = <Object?>[true, false, null];
      mockChannel((call) async {
        expect(call.method, 'canInstallPackages');
        return answers.removeAt(0);
      });
      const installer = AndroidUpdateInstaller();

      expect(await installer.canInstall(), isTrue);
      expect(await installer.canInstall(), isFalse);
      expect(await installer.canInstall(), isTrue);
    });

    test('openInstallPermissionSettings 走 openUnknownSourcesSettings', () async {
      MethodCall? received;
      mockChannel((call) async {
        received = call;
        return null;
      });

      await const AndroidUpdateInstaller().openInstallPermissionSettings();

      expect(received?.method, 'openUnknownSourcesSettings');
    });
  });
}
