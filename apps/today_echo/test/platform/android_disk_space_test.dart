/// Android 磁盘空间适配器测试：MethodChannel 假实现驱动。
library;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/platform/android/android_disk_space.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('原生返回字节数时透传', () async {
    const channel = MethodChannel(kEchoPlatformChannelName);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async {
        expect(call.method, 'freeDiskSpace');
        expect(call.arguments, '/data/user/0/cn.jiedev.today_echo/files');
        return 123456;
      },
    );

    final space = MethodChannelDiskSpace(channel: channel);
    expect(await space.freeBytes('/data/user/0/cn.jiedev.today_echo/files'), 123456);
  });

  test('原生返回 null 时抛 PlatformException', () async {
    const channel = MethodChannel(kEchoPlatformChannelName);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async => null,
    );

    final space = MethodChannelDiskSpace(channel: channel);
    await expectLater(space.freeBytes('/x'), throwsA(isA<PlatformException>()));
  });

  test('原生报错时异常上抛（AutoRecorder 按未知处理）', () async {
    const channel = MethodChannel(kEchoPlatformChannelName);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async {
        throw PlatformException(code: 'statfs_failed', message: 'no such dir');
      },
    );

    final space = MethodChannelDiskSpace(channel: channel);
    await expectLater(space.freeBytes('/x'), throwsA(isA<PlatformException>()));
  });
}
