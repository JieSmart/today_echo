/// 真实权限网关：macOS / Android 通知分支的返回与异常，以及麦克风探测的
/// 拒绝 / 异常映射（false 不吞异常）。
library;

import 'package:flutter/foundation.dart' show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/platform/permissions/real_permission_gateway.dart';

const _channel = MethodChannel('dexterous.com/flutter/local_notifications');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    // 真实 App 的插件注册由 GeneratedPluginRegistrant 完成；测试手工注册，
    // 让平台分支走到真实的 MethodChannel 实现。
    MacOSFlutterLocalNotificationsPlugin.registerWith();
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      _channel,
      null,
    );
  });

  group('麦克风', () {
    test('授权 / 拒绝都映射成 bool；拒绝不是异常', () async {
      expect(
        await const RealPermissionGateway(microphoneProbe: _granted).requestMicrophone(),
        isTrue,
      );
      expect(
        await const RealPermissionGateway(microphoneProbe: _denied).requestMicrophone(),
        isFalse,
      );
    });

    test('探测异常向上抛，不假装用户拒绝', () async {
      final gateway = RealPermissionGateway(
        microphoneProbe: () async => throw PlatformException(code: 'mic-unavailable'),
      );
      await expectLater(gateway.requestMicrophone(), throwsA(isA<PlatformException>()));
    });
  });

  group('通知：macOS 分支', () {
    test('requestPermissions 返回 true / false / null（null 归为拒绝）', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      final calls = <MethodCall>[];
      bool? result = true;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        _channel,
        (call) async {
          calls.add(call);
          return result;
        },
      );

      final gateway = const RealPermissionGateway();
      expect(await gateway.requestNotifications(), isTrue);
      expect(calls.single.method, 'requestPermissions');
      expect(calls.single.arguments, containsPair('alert', true));
      expect(calls.single.arguments, containsPair('sound', true));
      expect(calls.single.arguments, containsPair('badge', true));

      result = false;
      expect(await gateway.requestNotifications(), isFalse);

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        _channel,
        (call) async => null,
      );
      expect(await gateway.requestNotifications(), isFalse, reason: '插件返回 null 视为未授权');
    });

    test('平台通道异常向上抛', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        _channel,
        (call) async => throw PlatformException(code: 'denied', message: 'TCC'),
      );
      await expectLater(
        const RealPermissionGateway().requestNotifications(),
        throwsA(isA<PlatformException>()),
      );
    });
  });

  group('通知：Android 分支', () {
    test('requestNotificationsPermission 返回 true / false / null', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      final calls = <MethodCall>[];
      bool? result = true;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        _channel,
        (call) async {
          calls.add(call);
          return result;
        },
      );

      final gateway = const RealPermissionGateway();
      expect(await gateway.requestNotifications(), isTrue);
      expect(calls.single.method, 'requestNotificationsPermission');
      result = false;
      expect(await gateway.requestNotifications(), isFalse);
      result = null;
      expect(await gateway.requestNotifications(), isFalse);
    });

    test('异常（如权限被永久拒绝后插件抛错）向上抛', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        _channel,
        (call) async => throw PlatformException(code: 'permanently-denied'),
      );
      await expectLater(
        const RealPermissionGateway().requestNotifications(),
        throwsA(isA<PlatformException>()),
      );
    });
  });

  test('不支持的平台：直接 false，不触通道', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    expect(await const RealPermissionGateway().requestNotifications(), isFalse);
  });

  test('注入 notificationProbe 时完全替代平台实现', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final gateway = const RealPermissionGateway(notificationProbe: _denied);
    expect(await gateway.requestNotifications(), isFalse);
  });
}

Future<bool> _granted() async => true;
Future<bool> _denied() async => false;
