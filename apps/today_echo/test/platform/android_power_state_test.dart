/// 电源状态测试：battery_plus 通道假实现 + 纯映射 + 桌面常充电兜底。
library;

import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/platform/android/android_power_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('充电状态纯映射：charging / full 为充电', () {
    expect(BatteryPowerState.isChargingState(BatteryState.charging), isTrue);
    expect(BatteryPowerState.isChargingState(BatteryState.full), isTrue);
    expect(BatteryPowerState.isChargingState(BatteryState.discharging), isFalse);
    expect(BatteryPowerState.isChargingState(BatteryState.unknown), isFalse);
  });

  test('isCharging 走 battery_plus 通道', () async {
    const channel = MethodChannel('dev.fluttercommunity.plus/battery');
    var reply = 'charging';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async {
        expect(call.method, 'getBatteryState');
        return reply;
      },
    );

    final power = BatteryPowerState();
    expect(await power.isCharging(), isTrue);
    reply = 'discharging';
    expect(await power.isCharging(), isFalse);
    reply = 'full';
    expect(await power.isCharging(), isTrue);
  });

  test('watchCharging 先重放当前值（取消订阅后不触碰事件流）', () async {
    const methodChannel = MethodChannel('dev.fluttercommunity.plus/battery');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      methodChannel,
      (call) async => 'charging',
    );

    final power = BatteryPowerState();
    // .first 在拿到重放值后立即取消订阅，事件流尚未被监听。
    final first = await power.watchCharging().first;
    expect(first, isTrue);
  });

  test('AlwaysChargingPowerState 恒为充电', () async {
    const power = AlwaysChargingPowerState();
    expect(await power.isCharging(), isTrue);
    expect(power.watchCharging(), emitsDone);
  });
}
