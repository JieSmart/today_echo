/// `NativeLogSink` 的通道契约：注册原生日志文件路径，失败静默。
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:today_echo/services/native_log_sink.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('today_echo/native_log');
  final skip = !Platform.isMacOS;

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      null,
    );
  });

  test('setLogFile 通过原生通道注册日志路径', () async {
    MethodCall? received;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async {
        received = call;
        return null;
      },
    );

    await NativeLogSink.setLogFile('/tmp/echo/logs/native.log');

    expect(received?.method, 'setLogFile');
    expect((received?.arguments as Map)['path'], '/tmp/echo/logs/native.log');
  }, skip: skip);

  test('通道异常静默，不向启动链路抛出', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async => throw PlatformException(code: 'unavailable'),
    );

    await expectLater(NativeLogSink.setLogFile('/tmp/echo/logs/native.log'), completes);
  }, skip: skip);
}
